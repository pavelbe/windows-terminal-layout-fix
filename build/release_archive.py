#!/usr/bin/env python3
"""Generate or verify a release manifest for a portable Terminal archive.

manifest: measure an archive and write build/recovery-manifest-<tag>.json.
verify:   check a downloaded archive against an existing manifest.

A release may carry the reviewed settings/settings.json only. Live session state
(state.json, buffers, elevated prompts, dumps, traces, logs, backups) must never
leave the machine inside an archive, and the settings snapshot must be byte-
identical to the reviewed repository file.
"""

import argparse
import fnmatch
import hashlib
import json
import os
import stat
import sys
import zipfile

SESSION_STATE_PATTERNS = ("state.json", "buffer_*.txt", "elevated_*.txt")
SESSION_STATE_SUFFIXES = (".bak", ".dmp", ".etl", ".log", ".binlog")


def sha256_stream(handle):
    digest = hashlib.sha256()
    for chunk in iter(lambda: handle.read(1 << 20), b""):
        digest.update(chunk)
    return digest.hexdigest()


def checked_members(bundle, root):
    """Check every Windows destination before decompressing any payload."""
    members = {}
    destinations = {}
    for info in bundle.infolist():
        name = info.orig_filename.replace("\\", "/")
        is_dir = name.endswith("/")
        parts = (name[:-1] if is_dir else name).split("/")
        if parts[0] != root or (len(parts) == 1 and not is_dir):
            raise ValueError(f"archive entry outside the expected root {root}: {name!r}")
        if any(not part or part.endswith((" ", ".")) or
               any(ord(c) < 32 or c in '<>:"|?*' for c in part) for part in parts):
            raise ValueError(f"unsafe archive path: {name!r}")
        if stat.S_ISLNK(info.external_attr >> 16) or (is_dir and info.file_size):
            raise ValueError(f"unexpected archive entry type: {name!r}")

        relative = "/".join(parts[1:])
        key = tuple(part.casefold() for part in parts[1:])
        if key in destinations:
            raise ValueError(f"duplicate archive path: {name!r}")
        destinations[key] = is_dir
        if not is_dir:
            members[relative] = info

        base = parts[-1].casefold()
        allowed_settings = "settings" if is_dir else "settings/settings.json"
        if (("settings" in key and relative != allowed_settings)
                or base.endswith(SESSION_STATE_SUFFIXES)
                or any(fnmatch.fnmatchcase(base, pattern) for pattern in SESSION_STATE_PATTERNS)):
            raise ValueError(f"archive carries live session state under {name!r}")

    # Sorting by components puts the first descendant immediately after its
    # parent, without materializing every prefix of deeply nested names.
    ordered = sorted(destinations)
    for parent, child in zip(ordered, ordered[1:]):
        if not destinations[parent] and child[:len(parent)] == parent:
            raise ValueError("archive uses the same path for a file and directory")
    for required in (".portable", "WindowsTerminal.exe", "settings/settings.json"):
        if required not in members:
            raise ValueError(f"archive has no {required}")
    return members


def archive_entries(handle, root):
    with zipfile.ZipFile(handle) as bundle:
        members = checked_members(bundle, root)
        files = {}
        for name, info in members.items():
            with bundle.open(info) as member:
                files[name] = {"size": info.file_size, "sha256": sha256_stream(member)}
        return files


def fail(message):
    print(f"FAIL  {message}")
    return 1


def cmd_manifest(args):
    if os.path.lexists(args.out):
        return fail(f"manifest already exists: {args.out}")
    with open(args.archive, "rb") as handle:
        initial = os.fstat(handle.fileno())
        files = archive_entries(handle, args.root)
        handle.seek(0)
        digest = sha256_stream(handle)
        final = os.fstat(handle.fileno())
        if (initial.st_size, initial.st_mtime_ns) != (final.st_size, final.st_mtime_ns):
            return fail("archive changed while generating manifest")
    settings = files["settings/settings.json"]
    with open(args.reviewed_settings, "rb") as handle:
        reviewed = sha256_stream(handle)
    if settings["sha256"] != reviewed:
        return fail(
            "settings/settings.json differs from the reviewed repository snapshot "
            f"({settings['sha256'][:16]}... != {reviewed[:16]}...)"
        )
    manifest = {
        "schemaVersion": 1,
        "releaseTag": args.tag,
        "archive": {
            "name": os.path.basename(args.archive),
            "sha256": digest,
            "size": initial.st_size,
            "root": args.root,
        },
        "releaseReceipt": args.release_receipt,
        "upstreamTag": args.upstream_tag,
        "upstreamCommit": args.upstream_commit,
        "sourceCommit": args.source_commit,
        "proof": args.proof,
        "files": dict(sorted(files.items())),
    }
    with open(args.out, "x", encoding="utf-8", newline="\n") as handle:
        json.dump(manifest, handle, indent=2, ensure_ascii=False)
        handle.write("\n")
    print(f"PASS  wrote {args.out}: {len(files)} files, archive sha256 {manifest['archive']['sha256']}")
    return 0


def cmd_verify(args):
    with open(args.manifest, encoding="utf-8") as handle:
        manifest = json.load(handle)
    failures = 0

    def check(condition, message):
        nonlocal failures
        if condition:
            print(f"PASS  {message}")
        else:
            print(f"FAIL  {message}")
            failures += 1

    archive = manifest["archive"]
    with open(args.archive, "rb") as handle:
        if os.fstat(handle.fileno()).st_size != archive["size"]:
            return fail("archive size mismatched")
        actual_sha = sha256_stream(handle)
        if actual_sha != archive["sha256"]:
            return fail(f"archive sha256 mismatched ({actual_sha[:16]}...)")
        print("PASS  archive size and sha256 match manifest")
        files = archive_entries(handle, archive["root"])
    print("PASS  archive paths and session state checked")

    expected = manifest["files"]
    missing = sorted(set(expected) - set(files))
    extra = sorted(set(files) - set(expected))
    check(not missing, f"manifest files present in archive ({len(missing)} missing)")
    check(not extra, f"archive has no unexpected files ({len(extra)} extra)")

    mismatched = []
    for name in sorted(set(expected) & set(files)):
        if expected[name]["sha256"] != files[name]["sha256"] or expected[name]["size"] != files[name]["size"]:
            mismatched.append(name)
    check(not mismatched, f"every file hash and size matches ({len(mismatched)} mismatched)")

    print("")
    if failures:
        print(f"RESULT: FAIL ({failures})")
        return 1
    print("RESULT: PASS")
    return 0


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)

    manifest = sub.add_parser("manifest", help="measure an archive into a manifest")
    manifest.add_argument("archive")
    manifest.add_argument("--tag", required=True)
    manifest.add_argument("--root", required=True)
    manifest.add_argument("--release-receipt", required=True)
    manifest.add_argument("--upstream-tag", required=True)
    manifest.add_argument("--upstream-commit", required=True)
    manifest.add_argument("--source-commit", required=True)
    manifest.add_argument("--proof", required=True)
    manifest.add_argument("--reviewed-settings", required=True)
    manifest.add_argument("--out", required=True)
    manifest.set_defaults(func=cmd_manifest)

    verify = sub.add_parser("verify", help="verify an archive against a manifest")
    verify.add_argument("archive")
    verify.add_argument("--manifest", required=True)
    verify.set_defaults(func=cmd_verify)

    args = parser.parse_args(argv)
    try:
        return args.func(args)
    except (OSError, ValueError, KeyError, TypeError, zipfile.BadZipFile, RuntimeError) as error:
        return fail(str(error))


if __name__ == "__main__":
    sys.exit(main())
