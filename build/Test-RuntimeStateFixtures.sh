#!/usr/bin/env bash
# Read-only diagnostic against isolated two-build fixtures. Do not source HCA.
set -euo pipefail
repo="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
export HOME="$work" WT_TERMINAL_LOCALAPPDATA="$work/Local Data" HCA_ROOT="$work/hca"
export WT_STATE_DIR="$work/state"
unset WT_LAST_TERMINAL_FILE
resolver="$HCA_ROOT/modules/zsh/terminal/81-wt-split-panes.zsh"
fallback='Programs/WT-Layout-Fix-menu3/terminal-1'
first="$WT_TERMINAL_LOCALAPPDATA/$fallback"
last="$WT_TERMINAL_LOCALAPPDATA/Programs/WT-Layout-Fix-attn5/terminal-2"
record="$WT_STATE_DIR/wt-last-terminal.txt"
mkdir -p "$(dirname "$resolver")" "$WT_STATE_DIR" "$first/settings" "$last/settings" "$HCA_ROOT/tests"
printf "portable_dir=\"\$WT_TERMINAL_LOCALAPPDATA/%s\"\n" "$fallback" >"$resolver"
printf '%s\n' "$fallback" >"$HCA_ROOT/tests/test-wt-commands.sh"
for dir in "$first" "$last"; do
    touch "$dir/.portable"
    printf 'fake' >"$dir/WindowsTerminal.exe"
    cp "$repo/settings/settings.json" "$dir/settings/settings.json"
done
check() {
    local rc=0
    bash "$repo/build/Test-RuntimeState.sh" "${@:4}" >"$work/result" 2>&1 || rc=$?
    if [[ $rc != "$1" ]] || ! grep -Fq "$2" "$work/result"; then
        cat "$work/result"
        echo "FAIL  $3 (exit $rc)" >&2
        exit 1
    fi
    echo "PASS  $3"
}
printf '{}\n' >"$first/settings/settings.json"
printf '%s\n' "$last" >"$record"
check 0 'last-used' 'selected snapshot matches despite last-resort drift'
{
    printf '{\n    "initialPosition": "-2520,40",\n'
    tail -n +2 "$repo/settings/settings.json"
} >"$last/settings/settings.json"
check 1 'settings differ' 'monitor position stays opt-in'
check 0 'settings match' 'left monitor position matches' --initial-position '-2520,40'
check 1 'settings differ' 'wrong side still fails' --initial-position '40,40'
check 2 'Usage:' 'malformed position refused' --initial-position '1,2,3'
printf '\n' >>"$last/settings/settings.json"
check 1 'settings differ' 'other drift stays visible' --initial-position '-2520,40'
cp "$repo/settings/settings.json" "$first/settings/settings.json"
printf '{}\n' >"$last/settings/settings.json"
check 1 'settings differ' 'drift in selected build is visible'
rm "$record"
check 0 'last resort' 'absent record'
printf '%s\n' "$last" >"$record"
rm "$last/.portable"
check 0 'last resort' 'incomplete remembered build'
touch "$last/.portable"
export WT_LAST_TERMINAL_FILE="$work/explicit"
printf '%s\n' "$WT_TERMINAL_LOCALAPPDATA/Programs/../Programs/WT-Layout-Fix-attn5/terminal-2" >"$WT_LAST_TERMINAL_FILE"
check 0 'last resort' 'unsafe record rejected, override honored'
printf '%s\n' "$last" >"$WT_LAST_TERMINAL_FILE"
check 1 'settings differ' 'explicit last-build file'
rm "$resolver" "$last/WindowsTerminal.exe" "$first/WindowsTerminal.exe"
check 1 'no usable portable runtime' 'markers alone cannot pass'
