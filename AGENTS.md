# Windows Terminal Layout Fix — recovery repository

Public downstream patches and recovery kit for a tested Windows Terminal build.
Read README.md before changing this repository. This is not the upstream source
checkout and not the Atreno application.
Read UPDATING.md before porting, building, packaging or changing recovery steps.

HCA owns `wt` and AI commands; read the
[workspace ownership routes](README.md#maintainer-workspace-ownership).

- Repository is public by owner decision. Do not change visibility or enable Actions.
- Standing owner decision (2026-12-26) for this project only. Run its checks
  and builds without waiting for CPU load to drop or asking again. Keep memory
  and kernel pressure checks and run one job at a time in this checkout. For
  heavy work use `CAPACITY_LOAD_X10=999 CAPACITY_BUSY_PCT=100 ~/.claude/bin/capacity-ok.sh --wait 600`
  and record the measurement. This does not apply to other projects.
- Keep executable archives in reviewed GitHub Releases, not Git history;
  creating/replacing release assets still requires explicit owner authorization.
- Published `layout-fix.3` uses Stable `v1.25.2733.0` (the `rmb3` build); the
  daily candidate is `lf-menu3` with the three menu patches. Read README.md for
  the runtime and patch order. Source identity and original hashes in
  build/original-build-receipt.json are historical; do not overwrite them.
- The build recipe pins `lf-attn19` on `v1.25.3551.0` with numbered patches
  01–34 and the square icon. Read docs/attn-compact-20261227.md for evidence
  and pending manual acceptance. Keep earlier candidate records historical.
  Run build/Test-PatchChain.py against the pinned tag before rebuilding.
  For attention changes check both ordinary and `--tabColor` tabs, including
  a repeat reminder after a visit. Run build/Test-TabBlink.ps1 with
  -Run -Outline -Edge, then add -Active, -Completion and -Jump separately to check
  the selected tab pulse, notification priority and split pane colors.
  Run -Run -Edge -Compact separately with Windows animations on. Check
  both arrows, end, expiry, priority and focus. Keep the offline example
  in docs/Terminal-LF-Claude-compact.html. Keep the sender in the Claude
  repository and preserve the independent waiting and completion protocols.
  Check both themes at 100% scaling in separate runs with
  -Run -Outline -Palette dark and -Run -Outline -Palette light.
  Repeat both -Palette runs and the -Active run with -Maximized.
  Check launch, selection changes and maximize/restore on the same tab.
  Compare the top stroke to the visible monitor work area. The native tab
  may start off-screen.
  Run build/Test-Attention.py and build/Test-WaitingNavigation.py against
  the prepared native files. Run build/Test-SelectedOutline.py and
  build/Test-WaitingGroup.py too, then
  build/Test-WaitingWindows.ps1 against a pinned disposable trio. Keep
  production paths and the group marker in sync when porting patches 28–34.
  Run build/Test-ProjectTabs.py against the prepared source and
  build/Test-TabBlink.ps1 -Run -ProjectTitles on the pinned candidate.
  Keep docs/Terminal-LF-project-tabs.html synthetic. Check the header,
  tooltip and manual rename separately.
  Keep the offline signal comparison in
  docs/Terminal-LF-attn12-signals.html (Б, amber edge).
- Inside Terminal HCA follows the current portable runtime; outside, channel
  `layout-fix` selects the build where `wt` was used last and `lf-menu3` without
  a record (owner request 2026-12-22). A new build needs no routing edit.
- build/recovery-manifest.json belongs to the immutable layout-fix.1 archive.
  Keep both historical receipts and published assets unchanged. A new archive
  needs its own versioned manifest measured from the exact packaged bytes;
  hash equality never proves a fresh Windows smoke.
- settings/settings.json is the reviewed attention configuration. Never copy the
  live settings directory wholesale: state.json, buffer_*.txt, elevated_*.txt,
  dumps, traces and backups contain session data and must stay outside Git/releases.
- A settings-only change needs a reviewed JSON diff and byte comparison, not a
  rebuilt EXE or restamped archive receipt. If the live JSON already matches,
  do not create a copy or commit merely to record another check.
- Preserve profile GUIDs, command lines and native input bindings unless requested.
- Reuse docs/Terminal-LF-active-tab.html for the offline active tab comparison.
  Keep the original rows including Б (`duo`, Attn13) and Б₂ (`soft`, Attn14).
  Attn18 (`dim`) uses a single dark outer stroke at 60% and dims inactive
  fills by 20% in Light and Dark. Check selected and inactive colors together
  and verify both 4-DIP outward curves at the bottom of the selected tab.
- Do not close Terminal/WSL or restart agents to test restoration without permission.
- Use literal path-scoped Git writes and keep unrelated work untouched.
- Changes to source or dependencies need new build and manual acceptance evidence.
  A downstream recovery release does not mean Microsoft accepted or shipped the patch.
- Before a Microsoft submission, read its current CONTRIBUTING.md and AGENTS.md
  AI policy plus our CONTRIBUTING.md. Publication needs separate authority.
- Packaging must reject a build layout containing a settings directory before
  any writes, including settings entries inside an MSIX before extraction;
  read CONTRIBUTING.md for the offline regression. It is not build/UI proof.
- Before an owner-requested Explorer/Notepad++ open, read the project skill
  [.claude/skills/windows-desktop-open/SKILL.md](.claude/skills/windows-desktop-open/SKILL.md).

## Agent documentation language

Reply to the owner in Russian; write agent-facing docs, rules, skills, plans,
lessons and code comments in English. Translate the project-owned Russian
sections used in the current task as part of that bounded change, gradually.
Preserve safety requirements, executable examples, paths, Russian UI/help text,
literal evidence and existing Markdown anchors. Do not sweep unrelated files,
private history or global instructions. `CLAUDE.md` imports this same rule.
