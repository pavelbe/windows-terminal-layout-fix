#!/usr/bin/env bash
# Read-only drift check for the Windows Terminal recovery runtime.
#
# Reports portable runtimes installed under %LOCALAPPDATA%\Programs, compares
# the settings file used by the HCA outside-Terminal fallback with the reviewed
# repository snapshot, and checks that the resolver, its test fixture and the
# HCA runbook name the same runtime path. It never writes, launches, registers
# or switches anything; exit 1 means drift was found.
set -uo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
hca_root="${HCA_ROOT:-$HOME/hca-system-v3}"
resolver="$hca_root/modules/zsh/terminal/81-wt-split-panes.zsh"
ws_config="$hca_root/config/workspaces.yaml"
repo_settings="$repo_root/settings/settings.json"

failures=0
pass() { printf 'PASS  %s\n' "$*"; }
info() { printf 'INFO  %s\n' "$*"; }
fail() {
    printf 'FAIL  %s\n' "$*"
    failures=$((failures + 1))
}
skip() { printf 'SKIP  %s\n' "$*"; }

localappdata="${WT_TERMINAL_LOCALAPPDATA:-}"
if [[ -z "$localappdata" ]]; then
    win_path=""
    if command -v cmd.exe >/dev/null 2>&1; then
        win_path="$( (cd /mnt/c && cmd.exe /d /c 'echo %LOCALAPPDATA%') 2>/dev/null | tr -d '\r')"
    fi
    if [[ ! "$win_path" =~ ^[A-Za-z]:\\ ]] && [[ -x /init && -x /mnt/c/Windows/System32/cmd.exe ]]; then
        win_path="$( (cd /mnt/c && /init /mnt/c/Windows/System32/cmd.exe /d /c 'echo %LOCALAPPDATA%') 2>/dev/null | tr -d '\r')"
    fi
    if [[ ! "$win_path" =~ ^[A-Za-z]:\\ ]]; then
        fail "cannot determine LOCALAPPDATA; set WT_TERMINAL_LOCALAPPDATA"
        exit 2
    fi
    localappdata="$(wslpath -u "$win_path" 2>/dev/null)"
fi
if [[ ! -d "$localappdata" ]]; then
    fail "LOCALAPPDATA is not readable: ${localappdata:-<empty>}"
    exit 2
fi

# Older builds and paired monitors need an explicit comparison. Keep the default strict.
if (( $# == 0 )); then
    repo_sha="$(sha256sum "$repo_settings" 2>/dev/null | cut -d' ' -f1)"
elif [[ $# == 2 && $1 == --settings-commit && $2 =~ ^[0-9a-f]{7,40}$ ]]; then
    if ! repo_sha="$(git -C "$repo_root" cat-file blob "$2:settings/settings.json" | sha256sum | cut -d' ' -f1)"; then
        fail "cannot read settings from $2"
        exit 2
    fi
    info "reviewed settings commit: $2"
elif [[ $# == 2 && $1 == --initial-position && $2 =~ ^-?[0-9]+,-?[0-9]+$ ]]; then
    # Match the one inserted line in New-MonitorPair.ps1. Do not normalize
    # the selected JSON or accept coordinates inferred from that file.
    if ! repo_sha="$(sed "1a\\    \"initialPosition\": \"$2\"," "$repo_settings" | sha256sum | cut -d' ' -f1)"; then
        fail "cannot read the paired settings baseline"
        exit 2
    fi
    info "reviewed monitor position: $2"
else
    echo "Usage: $0 [--settings-commit SHA | --initial-position X,Y]" >&2
    exit 2
fi
if [[ -z "$repo_sha" ]]; then
    fail "missing repository settings snapshot: $repo_settings"
    exit 2
fi
info "repository settings sha256: $repo_sha"

# Mirror HCA's installed-build test without sourcing shell startup or recording wt.
usable_portable() {
    [[ $1 == "$localappdata"/Programs/* && $1 != */../* && $1 != *[[:cntrl:]\"%!]* &&
       -f "$1/WindowsTerminal.exe" && -f "$1/.portable" &&
       -f "$1/settings/settings.json" && -r "$1/settings/settings.json" ]]
}

usable=0
while IFS= read -r -d '' marker; do
    dir="${marker%/*}"
    if usable_portable "$dir"; then
        info "installed runtime: ${dir#"$localappdata/Programs/"}"
        usable=$((usable + 1))
    else
        info "incomplete runtime: ${dir#"$localappdata/Programs/"}"
    fi
done < <(find "$localappdata/Programs" -maxdepth 3 -name '.portable' -type f -print0 2>/dev/null | sort -z)

channel=layout-fix
if [[ -r "$ws_config" ]] && command -v yq >/dev/null 2>&1; then
    if ! channel="$(yq -r '.settings.windows_terminal_channel // "stable"' "$ws_config" 2>/dev/null)"; then
        fail "cannot read windows_terminal_channel"
    fi
    info "windows_terminal_channel: $channel"
else
    info "checking layout-fix channel only (workspace configuration unavailable)"
fi

# The literal path is a recovery default. The recorded installation wins when usable.
if [[ ! -f "$resolver" ]]; then
    skip "HCA resolver not found; selected build and settings not checked"
elif [[ $channel != layout-fix ]]; then
    skip "layout-fix is not the selected channel; portable settings not checked"
else
    # Read the literal variable in the resolver without evaluating it.
    # shellcheck disable=SC2016
    fallback_rel="$(sed -nE 's|^[[:space:]]*portable_dir="\$WT_TERMINAL_LOCALAPPDATA/(Programs/WT-Layout-Fix-[A-Za-z0-9._-]+/terminal-[A-Za-z0-9._-]+)"[[:space:]]*$|\1|p' "$resolver")"
    if [[ -z "$fallback_rel" || $fallback_rel == *$'\n'* ]]; then
        fail "expected one portable fallback assignment in $resolver"
    else
        last_file="${WT_LAST_TERMINAL_FILE:-${WT_STATE_DIR:-$HOME/.hca}/wt-last-terminal.txt}"
        selected=""
        if [[ -f "$last_file" && -r "$last_file" ]]; then selected="$(<"$last_file")"; fi
        if usable_portable "$selected"; then
            info "HCA last-used build: ${selected#"$localappdata/"}"
        else
            selected="$localappdata/$fallback_rel"
            info "HCA last resort: $fallback_rel"
        fi
        if ! usable_portable "$selected"; then
            fail "HCA selection needs WindowsTerminal.exe, .portable and readable settings/settings.json"
        else
            usable=1
            selected_sha="$(sha256sum "$selected/settings/settings.json" | cut -d' ' -f1)"
            if [[ "$selected_sha" == "$repo_sha" ]]; then
                pass "HCA selected settings match the repository snapshot"
            else
                fail "HCA selected settings differ from the repository snapshot (${selected_sha:-missing})"
            fi
            if exe_sha="$(sha256sum "$selected/WindowsTerminal.exe" | cut -d' ' -f1)"; then
                info "selected WindowsTerminal.exe sha256: $exe_sha"
            else
                fail "could not hash selected WindowsTerminal.exe"
            fi
        fi
    fi
fi
if ((usable == 0)); then
    fail "no usable portable runtime under $localappdata/Programs"
fi

# Cross-repository consistency: the resolver, its test fixture and the HCA
# runbook must name the same runtime path. A stale copy in any of them sends
# readers to a folder that no longer exists.
runtime_tail() {
    grep -oE 'WT-Layout-Fix-[A-Za-z0-9._-]+[\\/]terminal-[A-Za-z0-9._-]+' "$1" 2>/dev/null |
        tr '\134' '/' | sort -u
}
resolver_tails="$([[ -f "$resolver" ]] && runtime_tail "$resolver")"
if [[ -z "$resolver_tails" ]]; then
    skip "no runtime path found in the resolver; skipping path comparison"
else
    for reader in "test fixture:$hca_root/tests/test-wt-commands.sh" \
        "runbook:$hca_root/docs/04-commands/windows-terminal-tabs-panels.md"; do
        label="${reader%%:*}"
        file="${reader#*:}"
        if [[ ! -f "$file" ]]; then
            skip "$label not found: $file"
            continue
        fi
        tails="$(runtime_tail "$file")"
        if [[ -z "$tails" ]]; then
            fail "$label has no runtime path"
        elif [[ "$tails" == "$resolver_tails" ]]; then
            pass "$label matches the resolver path"
        else
            fail "$label names a different runtime: $(printf '%s' "$tails" | tr '\n' ' ')"
        fi
    done
fi

echo ""
if ((failures > 0)); then
    printf 'RESULT: FAIL (%d)\n' "$failures"
    exit 1
fi
printf 'RESULT: PASS\n'
