#!/usr/bin/env bash
# Self-test for build/release_archive.py using synthetic archives.
# Every case asserts the exit code and the expected diagnostic, so a broken
# guard fails loudly instead of passing silently.
set -uo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tool="$repo_root/build/release_archive.py"
reviewed_settings="$repo_root/settings/settings.json"
work="$(mktemp -d /tmp/lf-release-selftest.XXXXXX)" || exit 1
trap 'rm -rf -- "$work"' EXIT
trap 'exit 1' INT TERM

passed=0
failed=0
pass() {
    printf 'PASS  %s\n' "$*"
    passed=$((passed + 1))
}
fail() {
    printf 'FAIL  %s\n' "$*"
    failed=$((failed + 1))
}

python3 -I - "$work" "$reviewed_settings" <<'PY' || exit 1
import hashlib, json, os, sys, warnings, zipfile
work, reviewed = sys.argv[1], sys.argv[2]
root = 'WT-Layout-Fix-1.25.2733.0-layout-fix.3'
settings = open(reviewed, 'rb').read()

def make(name, extra=None, settings_bytes=None, omit=None):
    path = os.path.join(work, name)
    with zipfile.ZipFile(path, 'w') as bundle:
        bundle.writestr(root + '/settings/', b'')
        if omit != 'marker':
            bundle.writestr(root + '/.portable', b'')
        if omit != 'exe':
            bundle.writestr(root + '/WindowsTerminal.exe', b'EXE')
        bundle.writestr(root + '/settings/settings.json', settings if settings_bytes is None else settings_bytes)
        for key, value in (extra or {}).items():
            bundle.writestr(root + '/' + key, value)
    return path

make('good.zip')
make('tampered.zip', settings_bytes=b'x' * len(settings))
make('bad-settings.zip', settings_bytes=b'{"other":1}')
make('state.zip', extra={'settings/state.json': b'{}'})
make('nested.zip', extra={'settings/backup/notes.txt': b'private'})
make('second.zip', extra={'other/settings/settings.json': b'unreviewed'})
make('collision.zip', extra={'Files': b'data', 'files/sub/x.txt': b'data'})
make('case.zip', extra={'Settings/extra.json': b'private'})
make('state-case.zip', extra={'logs/STATE.JSON': b'private'})
make('buffer.zip', extra={'BUFFER_1.TXT': b'private'})
make('log.zip', extra={'build.BINLOG': b'private'})
make('parent.zip', extra={'../escaped.txt': b'bad'})
make('alias.zip', extra={'Settings\\SETTINGS.json': b'bad'})
make('trailing.zip', extra={'settings./other.json': b'bad'})
make('stream.zip', extra={'WindowsTerminal.exe:rec': b'bad'})
make('marker.zip', omit='marker')
make('exe.zip', omit='exe')
with warnings.catch_warnings():
    warnings.simplefilter('ignore', UserWarning)
    dup = make('duplicate.zip', extra={'settings/settings.json': settings})
with zipfile.ZipFile(dup) as bundle:
    files = {i.filename[len(root)+1:]: dict(size=i.file_size, sha256=hashlib.sha256(bundle.read(i)).hexdigest())
             for i in bundle.infolist() if not i.is_dir()}
with open(os.path.join(work, 'duplicate.json'), 'w') as f:
    json.dump(dict(archive=dict(root=root, size=os.path.getsize(dup),
              sha256=hashlib.sha256(open(dup, 'rb').read()).hexdigest()), files=files), f)
with zipfile.ZipFile(make('outside.zip'), 'a') as bundle:
    bundle.writestr('other/', b'')
with open(os.path.join(work, 'existing.json'), 'w') as f:
    f.write('preserve')
with open(os.path.join(work, 'broken.zip'), 'wb') as f:
    f.write(b'not a zip')
PY

run_manifest() {
    python3 -I "$tool" manifest "$1" --tag selftest --root "WT-Layout-Fix-1.25.2733.0-layout-fix.3" \
        --release-receipt x --upstream-tag u --upstream-commit c --source-commit s \
        --proof p --reviewed-settings "$reviewed_settings" --out "$2" >"$3" 2>&1
}
run_verify() {
    python3 -I "$tool" verify "$1" --manifest "$2" >"$3" 2>&1
}

expect() {
    local label=$1 expected=$2 actual=$3 log=$4 pattern=$5
    if [[ "$actual" != "$expected" ]]; then
        fail "$label: exit $actual, expected $expected"
        sed 's/^/      /' "$log"
        return
    fi
    if ! grep -q "$pattern" "$log"; then
        fail "$label: missing '$pattern'"
        sed 's/^/      /' "$log"
        return
    fi
    pass "$label"
}

run_manifest "$work/good.zip" "$work/good.json" "$work/gen-good.log"
expect "manifest accepts a reviewed archive" 0 "$?" "$work/gen-good.log" 'PASS  wrote'

run_verify "$work/good.zip" "$work/good.json" "$work/verify-good.log"
expect "verify accepts an intact archive" 0 "$?" "$work/verify-good.log" 'RESULT: PASS'

run_verify "$work/tampered.zip" "$work/good.json" "$work/verify-tampered.log"
expect "verify rejects tampered bytes" 1 "$?" "$work/verify-tampered.log" 'mismatched'

run_manifest "$work/bad-settings.zip" "$work/bad.json" "$work/gen-badsettings.log"
expect "manifest rejects a settings snapshot that differs from the repository" 1 "$?" \
    "$work/gen-badsettings.log" 'differs from the reviewed repository snapshot'

run_manifest "$work/state.zip" "$work/state.json" "$work/gen-state.log"
expect "manifest rejects live session state" 1 "$?" "$work/gen-state.log" 'carries live session state'

for case in nested second collision case state-case buffer log parent alias duplicate trailing stream marker exe outside broken; do
    run_manifest "$work/$case.zip" "$work/$case.out" "$work/$case.log"
    expect "manifest refuses $case" 1 "$?" "$work/$case.log" '^FAIL '
    if [[ -e "$work/$case.out" ]]; then fail "unexpected manifest for $case"; fi
done
run_manifest "$work/good.zip" "$work/existing.json" "$work/existing.log"
expect "manifest preserves existing output" 1 "$?" "$work/existing.log" 'exists'
if [[ $(<"$work/existing.json") != preserve ]]; then fail 'overwrote prior manifest'; fi
run_verify "$work/duplicate.zip" "$work/duplicate.json" "$work/dup.log"
expect "verify rejects duplicate entries even with matching archive hash" 1 "$?" "$work/dup.log" 'duplicate'
run_verify "$work/broken.zip" "$work/good.json" "$work/size.log"
expect "size mismatch stops before parsing ZIP" 1 "$?" "$work/size.log" 'size mismatched'

echo ""
printf 'RESULT: %s (%d passed, %d failed)\n' \
    "$([[ $failed -eq 0 ]] && echo PASS || echo FAIL)" "$passed" "$failed"
[[ $failed -eq 0 ]]
