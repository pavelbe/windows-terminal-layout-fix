#!/usr/bin/env python3
"""Replay the Terminal patches in a disposable Git index and check the build pins.

The supplied Microsoft Terminal checkout needs the pinned commit. Its working
files, index and object database remain untouched. Run from WSL with Python 3.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile


KIT = Path(__file__).resolve().parents[1]
RECIPE = "build/Build-StableCandidate-20261026.ps1"


def historical_file(revision, path):
    return subprocess.check_output(["git", "-C", KIT, "cat-file", "blob", f"{revision}:{path}"])


def replay(source, recipe, patches):
    tag = re.search(r"^\$ExpectedTag = '([^']+)'", recipe, re.M)[1]
    commit = re.search(r"^\$ExpectedCommit = '([0-9a-f]{40})'", recipe, re.M)[1]
    pins = dict(re.findall(r"^    '((?:src|res)/[^']+)' = '([0-9a-f]{64})'", recipe, re.M))
    env = os.environ.copy()

    def git(*args):
        return subprocess.check_output(["git", "-C", source, *args], env=env)

    if git("rev-parse", f"refs/tags/{tag}^{{commit}}").decode().strip() != commit:
        raise SystemExit(f"Unexpected commit for {tag}")
    objects = git("rev-parse", "--path-format=absolute", "--git-path", "objects").decode().strip()
    with tempfile.TemporaryDirectory() as work:
        (Path(work) / "objects").mkdir()
        env.update(GIT_INDEX_FILE=str(Path(work) / "index"),
                   GIT_OBJECT_DIRECTORY=str(Path(work) / "objects"),
                   GIT_ALTERNATE_OBJECT_DIRECTORIES=objects)
        git("read-tree", commit)
        if patches is None:
            patches = sorted((KIT / "patches" / tag).glob("*.patch"))
            if not patches or any(not p.name.startswith(f"{i:02}-") for i, p in enumerate(patches, 1)):
                raise SystemExit("Missing or out-of-order numbered patches")
        for patch in patches:
            git("apply", "--cached", "--check", patch)
            git("apply", "--cached", patch)
        files = set(git("diff", "--cached", "--name-only", commit).decode().splitlines())
        files.add("res/terminal.ico")
        if files != set(pins):
            raise SystemExit(f"Patch inventory differs from recipe: {sorted(files ^ set(pins))}")
        for path, digest in pins.items():
            data = (KIT / "assets/terminal-lf-square.ico").read_bytes() if path == "res/terminal.ico" else git("show", ":" + path)
            if hashlib.sha256(data).hexdigest() != digest:
                raise SystemExit(f"Patched bytes differ from recipe: {path}")
    print(f"PASS  {tag} + {len(patches)} patches and icon match all {len(pins)} source pins")


def legacy_replay(source):
    receipt = json.loads((KIT / "build/release-receipt-layout-fix.3.json").read_text(encoding="utf-8"))
    patches = []
    for item in receipt["patchOrder"]:
        patch = KIT / item["path"]
        if hashlib.sha256(patch.read_bytes()).hexdigest() != item["sha256"]:
            raise SystemExit(f"Published patch differs: {patch.name}")
        patches.append(patch)
    patches.extend(KIT / "patches" / f"{name}.patch" for name in (
        "utility-menu-below-separator", "explorer-profile-opens-folder", "explorer-profile-shortcut",
        "clipboard-paste-parity", "diagnostic-build-version", "diagnostic-format"))
    # The later named-target change replaced patches 9 and 10 after paste3.
    named = "71579c70340538b4ff296f6a3da29669ea5fef31"
    paste3 = "aac43eb3725046e8b7a2dd15d949712a1c97e943"
    print("Checking unnumbered patches with named Explorer targets", flush=True)
    replay(source, historical_file(named, RECIPE).decode(), patches)
    with tempfile.TemporaryDirectory() as work:
        for i in (8, 9):
            path = Path(work) / patches[i].name
            path.write_bytes(historical_file(paste3, patches[i].relative_to(KIT)))
            patches[i] = path
        print("Checking paste3 with the original Explorer patches", flush=True)
        replay(source, historical_file(paste3, RECIPE).decode(), patches)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("--legacy", action="store_true",
                        help="check the two 1.25.2733.0 recipes using this kit's Git history")
    args = parser.parse_args()
    source = args.source.resolve(strict=True)
    if args.legacy:
        legacy_replay(source)
    else:
        replay(source, (KIT / RECIPE).read_text(encoding="utf-8"), None)


if __name__ == "__main__":
    main()
