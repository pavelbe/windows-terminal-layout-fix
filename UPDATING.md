# Updating Windows Terminal and porting our patches

**2026-12-27.** The current recipe targets [lf-attn19](docs/attn-compact-20261227.md)
on `v1.25.3551.0`. Use the numbered patches in `patches/v1.25.3551.0`
in order, followed by the square icon. Earlier results for
[lf-attn18](docs/attn-dim-20261227.md),
[lf-attn16](docs/attn-maximized-20261227.md),
[lf-attn15](docs/attn-projects-20261227.md),
[lf-attn14](docs/attn-soft-20261227.md),
[lf-attn13](docs/attn-group-20261226.md),
[lf-attn12](docs/attn-edge-20261226.md),
[lf-attn11](docs/attn-active-20261226.md),
[lf-attn10](docs/attn-outline-20261226.md),
[lf-attn9](docs/attn-completion-20261226.md),
[lf-attn8](docs/attn-reminders-20261226.md),
[lf-attn6](docs/attn-candidate-20261226.md),
[lf-attn5](docs/attn-candidate-20261222.md) and [paste3](docs/paste-candidate-20261103.md)
apply to those builds only.
The first Stable build evidence remains in [the dated report](docs/upgrade-20261026.md).
[README.md](README.md) owns the
current runtime and recovery status. Obtain Microsoft's source separately;
this repository is the recovery kit.

<a id="1-сначала-проверить-официальный-релиз"></a>
## 1. Check the exact official release

Read [Microsoft releases](https://github.com/microsoft/terminal/releases) and
[#11522](https://github.com/microsoft/terminal/issues/11522), including linked PRs.
Check the **exact release tag**, not only `main`, a closed issue or "Latest":
stable and Preview/prereleases are distinct. Latest check, 2026-10-27: Stable
`v1.25.2733.0` and Preview `v1.26.2734.0` were the newest published versions in
their channels, and #11522 was open.
Recheck for the actual upgrade; these are dated observations, not
current-version claims. See the [dated candidate report](docs/upgrade-20261026.md).

Read-only discovery:

```bash
gh api 'repos/microsoft/terminal/releases?per_page=10' --jq '.[] | [.tag_name, .prerelease, .published_at] | @tsv'
gh issue view 11522 --repo microsoft/terminal --comments
```

First test an **official unpatched x64 unpackaged ZIP** beside the working build.
Extract to a new directory; create `.portable` beside the EXE **before first
launch**, then copy only the reviewed JSON to `settings/settings.json`.
Launch the full `WindowsTerminal.exe` path and verify the actual process path.
A new window is not proof that a new build/process was launched.
See [Microsoft distribution types](https://learn.microsoft.com/en-us/windows/terminal/distributions).

- If upstream passes section 6, prefer it. Retire only patches whose behavior
  is now covered; configuration and the HCA Codex workaround need separate checks.
- If the layout freeze remains, port that patch using sections 3–5.
- If source or behavior is unclear, keep the working build and investigate the
  exact candidate. A clean patch application does not prove a fix.

<a id="2-сохранить-рабочее-состояние"></a>
## 2. Preserve the working installation

Save the current JSON and review its diff as described in README.
On 2026-11-06 the daily runtime on this PC was
`WT-Layout-Fix-1.25.2733.0-lf-menu3` — the accepted `rmb3` build plus the three
menu patches. Its settings then matched the
repository snapshot. The earlier `WT-Layout-Fix-1.25.1912.0`,
`WT-Layout-Fix-1.25.1912.0-clipboard-files-test`,
`WT-Layout-Fix-1.25.1912.0-tab-color-test` and
`WT-Layout-Fix-1.25.2733.0-lf-diag2` folders are not installed; their
receipts and the published `layout-fix.2` archive remain historical evidence.
Do not overwrite or delete the accepted `lf-menu3` runtime during candidate
preparation. Verify the actual rollback folder and shortcut before a switch.
Historical receipts for `rmb3` and `lf-menu2` do not establish that they are still installed.
Inside a Windows Terminal session, HCA follows the current portable
runtime. Outside Terminal, the `layout-fix` fallback selects the build where
`wt` was used last, and `lf-menu3` without such a record (2026-12-22).
Candidates use separate directories, never a symlink to shared live settings.

To migrate tabs/buffers later, save work and exit the old Terminal normally,
then make a **private local copy of its complete settings directory**.
It contains session text: never commit or release it. Initial comparisons need
only the JSON; move session state separately after acceptance.
Keep the old state copy because newer formats may not be backward-compatible.
This does not preserve live agent processes.

An upgrade does not require `wsl --shutdown`, BIOS changes or reinstalling the
distribution. Close working windows only in the owner-approved transition window.

<a id="3-получить-исходники-и-проверить-патч"></a>
## 3. Obtain source and check each patch

Previous `layout-fix.2` archive base: `v1.25.1912.0`,
SHA `1cea42d433253d95c4487a3037db48197b5e72f4`.
Published `layout-fix.3` base: Stable `v1.25.2733.0`, commit
`dc8ae365847d41f62d1ebca93815bb00959bc12f`.
[patches/layout-fix.patch](patches/layout-fix.patch) comes from source commit
`a34eea7b524f7516c68014a14bb94e215520e0fc`.
It is a C++ source diff; **it cannot be applied to an EXE or MSIX**. Port and
re-check it against the selected tag; a clean apply does not prove semantics.

The current `lf-attn19` base is `v1.25.3551.0`, commit
`b0ed9a1e1dbf715edf6f9188882cea3901037a51`. Use patches 01–34 on this tag.
For `lf-attn18` stop at 33 and use the build recipe at `fd410cb`.
For `lf-attn15` stop at 30 and use the build recipe at `772c70e`.
For `lf-attn14` stop at 29 and use the build recipe at `7286a06`.
For `lf-attn13` stop at 28 and use the build recipe at `9e71003`.
For `lf-attn12` stop at 27 and use the build recipe at `7236a69`.
For `lf-attn11` stop at 25 and use the build recipe at `da9038e`.
For `lf-attn10` stop at 24 and use the build recipe at `4be775f`.
For `lf-attn9` stop at 23 and use the build recipe at `cecc860`.
For `lf-attn8` stop at 22 and use the build recipe at `e82b65f`.
For `lf-attn5` stop at 19. For `lf-attn6` stop at 20 and use the build
recipe at `c7ba0b2`. For the two published archives use their own
bases above and the first seven (`layout-fix.3`) or three (`layout-fix.2`)
unnumbered patches from README. Use an NTFS checkout for MSBuild.

From the recovery repository in WSL:

```bash
wt_tag='v1.25.3551.0'
wt_source="/mnt/c/Users/Pavel/Source/terminal-$wt_tag"
wt_patch="$PWD/patches/$wt_tag/01-layout-fix.patch"
```

Use a new, nonexistent destination, not an old checkout:

```bash
test ! -e "$wt_source"
git -c core.autocrlf=false clone --branch "$wt_tag" --single-branch --depth 1 https://github.com/microsoft/terminal.git "$wt_source"
```

Stop on any failed command. These are operator templates: agents replace
source/tag variables with verified **literal paths/tags**
and set the source working directory. Continue as separate commands:

```bash
git -C "$wt_source" rev-parse HEAD
git -C "$wt_source" describe --tags --exact-match
git -C "$wt_source" status --short
git -C "$wt_source" submodule update --init --recursive
git -C "$wt_source" apply --check "$wt_patch"
```

Match HEAD to the selected tag's commit; release API `target_commitish: main`
is not a pinned SHA. The tree must be clean before patch checking.

| Result | Action |
| --- | --- |
| `apply --check` passes | Read all three affected contexts, then apply |
| Forward check fails; `apply --reverse --check` passes | Changes are already present; do not reapply; verify behavior |
| Both fail | Investigate refactoring, partial fixes or a different base manually |

Apply **only after a successful forward check and context review**:

```bash
git -C "$wt_source" apply "$wt_patch"
git -C "$wt_source" -c core.whitespace=cr-at-eol diff --check
git -C "$wt_source" diff --stat
```

Repeat the check, review and application for each remaining patch in numeric
order. Copy `assets/terminal-lf-square.ico` to `res/terminal.ico` in the prepared
checkout. Validate the entire series against a temporary Git index and the
recipe's source hashes. The first test uses the tagged commit irrespective of
working files. The next four compile selected logic from the prepared files
with synthetic inputs using a C++20 compiler. The final test checks the XAML
template in all three themes. The Windows build plan verifies the actual checkout.

```bash
python3 -I build/Test-PatchChain.py "$wt_source"
python3 -I build/Test-Attention.py "$wt_source"
python3 -I build/Test-WaitingNavigation.py "$wt_source"
python3 -I build/Test-WaitingGroup.py "$wt_source"
python3 -I build/Test-ProjectTabs.py "$wt_source"
python3 -I build/Test-SelectedOutline.py "$wt_source"
```

Do not force incompatibility with `--reject`, whitespace ignoring or automatic
`--3way`. Preserve original patch bytes, including CRLF context in
`TermControl.cpp`; do not run a formatter on patch files.

Preserve semantics when porting:

1. `TerminalPage.h`: `_updatingTerminalSettings` belongs to the page.
2. `TerminalPage.cpp`: defer window-wide `_updateThemeColors` while applying
   settings to tabs; restore previous state with a scope guard. Preserve the
   existing final refresh and icon/title/ActionMap/tab updates.
3. `TermControl.cpp`: notify `BackgroundBrush` changes when the object **or
   color** changes, including SolidColorBrush and AcrylicBrush. Equal backgrounds
   must not generate redundant notifications; preserve TintColor/FallbackColor changes.

Do not transplant a guard if upstream replaced its underlying path.
Record the new diff against the **new upstream SHA**, exact file list and patch
SHA256. Keep old patches in history/releases. A clean `git apply` proves context,
not semantics, compilation or behavior.

Clipboard patches have independent acceptance from the layout fix. On the
original base, apply `layout-fix.patch`, then `clipboard-image-paste.patch`
(source `2d4c28b`), then `clipboard-files-paste.patch`; check and read each diff
before applying it. On a new upstream tag, test screenshot **and multi-file**
paste first: either patch may become unnecessary independently of the others.

The separate 2026-09-28 candidate adds `preserve-runtime-tab-color.patch` after
the clipboard patches. It retains OSC 4;264 color on unchanged settings reload,
applies actual profile color changes/removal, and preserves configured reset
defaults and StartingTabColor precedence. Run `Terminal.Core.Unit.Tests.dll`
through TAEF (including both TabColor tests), then build the application. Test
RU/EN with an OSC-colored pane while Codex runs, pane focus/split, explicit color
reset and actual settings changes. The owner's color/copy smoke is recorded in
README; it does not certify every native interaction or the rare tab-drop crash.

The 2026-10-29 diagnostic candidate then adds
`patches/connection-lifecycle-diagnostics.patch` on Stable `v1.25.2733.0`.
It records only lifecycle metadata, before notifications can close the pane.
It leaves shell exit codes and `closeOnExit` decisions unchanged. Reproduction,
bounded log behavior and the isolated native smoke are documented in
[connection diagnostics](docs/connection-diagnostics-20261029.md).

The 2026-11-01 exit-notice suppression patch,
`patches/suppress-exit-notice-on-auto-close.patch`, applies after the diagnostics
patch on the same base. It skips the informational `ProcessExited` text when the
pane's `closeOnExit` policy will close that pane anyway, so the text cannot flash
before the asynchronous pane removal. Exit codes, `closeOnExit` decisions and
launch-failure text are unchanged; the notice stays for panes that remain open.
It touches `ConptyConnection.idl/.h/.cpp` and `TerminalPaneContent.h/.cpp`;
`TerminalPaneContent` pushes the policy through `TermControl::Connection()`.
Policy is re-applied on settings reload, `MarkAsDefterm()` and every control
state change (Enter-restart). Rationale, behavior matrix, rejected alternatives
and residual risks:
[exit-notice suppression](docs/exit-notice-suppression-20261101.md).

Preserve text precedence, complete CF_HDROP enumeration, one paste per file,
one warning for the whole selection, per-pane bracketed-paste behavior,
background bitmap encoding after CloseClipboard, exclusive unique PNG creation
and failed-write cleanup. Never inject Enter or replace the system clipboard.
The owner accepted screenshots/text in the first candidate; multi-file candidate
acceptance and promotion are tracked in README, not inferred from build success.

After the three menu patches, `patches/clipboard-paste-parity.patch` adds the
`paste1` clipboard changes. Screenshot paths use the same quoting as Explorer
paths; broadcast text/images use each receiving pane's bracketed-paste mode.
The original tab is retained before async clipboard access, so changing focus
does not redirect a pending broadcast to another tab. The native header smoke
checks quoting and paste boundaries; tab-switch UI acceptance stays separate.

<a id="4-собрать-на-windows"></a>
## 4. Build on Windows

Read README, `doc/building.md`, `.vsconfig` and build scripts from the
**selected tag**. The [main-branch guide](https://github.com/microsoft/terminal/blob/main/doc/building.md)
is only a pointer; requirements can change. The original base documents
PowerShell 7+, VS 2022 Desktop C++, UWP/v143 tools and Windows SDK 22621;
tests need the .NET Framework Targeting Pack. See the
[base README](https://github.com/microsoft/terminal/blob/v1.25.1912.0/README.md).
The current recipe uses VS 2026 Build Tools and Windows SDK 26100.
The earlier 1.25.2733.0 installation is documented in the dated report.

Do not treat old receipt versions as a new release's requirements.
Record actual VS/MSBuild/MSVC/SDK/NuGet versions and submodule SHAs.
Do not upgrade dependencies beyond the tag's requirements merely to make it build.

Use PowerShell 7 on Windows. The [pinned recipe](build/Build-StableCandidate-20261026.ps1)
verifies the exact source status and hashes before writing build outputs.
Start with its read-only plan from the reviewed local copy described below.
Run the second command only for an intentional build after the plan succeeds.

```powershell
.\Build-StableCandidate-20261026.ps1
.\Build-StableCandidate-20261026.ps1 -Run
```

For this tag restore `src\cascadia\CascadiaPackage\CascadiaPackage.wapproj`
with `-SolutionDirectory` pointing to the checkout, then restore
`dep\nuget\packages.config` separately. A full solution restore includes WPF
samples whose reference packs were missing from the feed. Keep
`OpenConsole.slnx` as the MSBuild input and target `Terminal\CascadiaPackage`.
The recipe checks both NuGet exits and pins the versioning inputs.
Building CascadiaPackage does not execute unit tests. Build/run the appropriate
TerminalApp/Control/Settings Model tests from the chosen tag and record each exit.
Missing dependencies or unexecuted tests are `NOT RUN`.
UIA tests control the mouse; run them only during an agreed test window.

Keep dependent phases sequential: clone, submodule update, tag verification and
patch checks; then the two NuGet restores, package build, selected test-project
build, tests and any packaging. There is no machine-global heavy lock. Preserve
each phase exit and do not run concurrent MSBuild commands that write to the
same checkout's `bin` or `obj` directories. For `v1.25.3551.0` use the
[square LF icon overlay](assets/README.md) at `res/terminal.ico`.
The numbered patches include the layout, clipboard, diagnostics and menu
changes, followed by attention, keyboard layout test and summon changes.
Patch 20 corrects the Explorer shortcut and progress indicator and reduces
work for unchanged lists of waiting panes.
Patch 21 recognizes the watcher's return to alternating colors after a visit.
Patch 22 reads the frame palette independently of the starting tab color.
Patch 23 forwards a completion signal through Terminal Core and Control to
the originating tab. Pair it with a sender that emits the exact
[completion sequence](docs/attn-completion-20261226.md#signal).
Rebuild the control and application together after the WinRT interface change.
Patch 24 draws the selection outline over the middle column of the WinUI
tab template. When porting, check the template root, column order and
selection states against the new WinUI version. Compare the result with
row Б of the [offline demo](docs/Terminal-LF-active-tab.html).
Patch 25 keeps the pulse visible on selected tabs. Check a steady legacy
marker on a pinned orange project and a single error frame. Clearing either
phase must restore the project color. Keep the existing reminder and
completion checks for background tabs and split panes.
Patch 26 scrolls on explicit navigation, retains pending completion per pane
and timestamps waiting states for the tooltip. Preserve forward and wrap
order before falling back to the current pane.
Patch 27 replaces the header pulse with the [amber edge](docs/attn-edge-20261226.md).
Check the WinUI template columns, the shared composition animation, the
foreground window and viewport transitions. Rebuild the app and control
together for the new ScrollbackChanged event.
Patch 28 routes the waiting hotkey across the three installed portable paths.
Keep the versioned directory names, marker and probe fixtures aligned. On a
port, review the activation and shutdown paths and recheck all three roles,
including lost replies and a changed binding. Keep IPC limited to navigation.
Patch 29 changes the outline in Light and Dark. Compare with Б₂ at 60% in
the [offline demo](docs/Terminal-LF-active-tab.html). Keep the original
system brushes and thicker outer stroke for HighContrast. The same patch
advances the three path suffixes and window property to generation 14.
Patch 30 uses the reported directory of the active pane as the tab label.
Keep the application title for window clients and hover. Verify directory-only
changes, duplicate tabs, manual names, locked titles and both sides of a
split. Check the header at narrow widths. Advance the waiting group to 15.
Patch 31 insets only the outline of a maximized title-bar tab by 2 DIPs.
Check the initial selection, tabs created while maximized and restore with
the same tab selected. At 100% the native header can start one pixel above
the monitor work area. Check visible rows even when PrintWindow also
captures the hidden part of the window. Advance the waiting group to 16.
Patch 32 moves the dark stroke to the outer edge and removes the white
stroke in Light and Dark. Preserve HighContrast. Apply 20% black to the
inactive brush after the theme override and before calculating contrast.
Check every inactive fill against the row color on each selection. Include
an ordinary tab and check the active color and agent indicators separately.
Advance the three paths and waiting group to 17.
Patch 33 follows the native 4-DIP flares at the lower corners. Recheck
the selected geometry in the installed WinUI template before porting.
At 100% sample the bend and tip on both sides and check the fill where
the straight stroke used to end. Preserve the open bottom, the inset,
HighContrast and input passthrough. Advance the waiting group to 18.
Patch 34 carries the two exact [Claude compact signals](docs/attn-compact-20261227.md#signal)
from the VT parser to the tab. Rebuild the control and application together.
Keep the latest active pane deadline separate from the taskbar and waiting
queue. Advance all three waiting group paths and the window property to 19.
Keep the verified EXE version and both Windows probes in sync on each port.

### Earlier candidates on 1.25.2733.0

The prepared
[utility-menu patch](patches/utility-menu-below-separator.patch),
[explorer-profile patch](patches/explorer-profile-opens-folder.patch) and
[explorer-profile shortcut patch](patches/explorer-profile-shortcut.patch) are
in the daily `lf-menu2` and `lf-menu3` candidates but not in any published
archive; they move
new-tab entries placed after a separator below Terminal's own separator and open
an `explorer.exe` profile's folder without a pane — a bare `explorer.exe` opens
the running build's folder and an argument opens that target — both from the
menu item and from its generated keyboard shortcut.
The first
unbranded build's frozen recipe and receipts remain historical evidence.
The earlier `paste3` recipe used `local-layoutfix-paste3`.
`paste2` adds
`patches/diagnostic-build-version.patch` after `paste1`: the connection project
passes `ProductStringVersion` into the logger at compilation, so no version-file
read is added to connection start. Its project file and source are pinned too.
`paste3` then applies
`patches/diagnostic-format.patch`, a whitespace-only logger correction.
Preserve the CRLF context of `TerminalConnection.vcxproj` in patch 12.
For the November 3 paste builds use patches 9 and 10 from `aac43eb`.
The November 6 revision `71579c7` added named Explorer targets. To replay
both source variants with a local copy of tag `v1.25.2733.0` and the kit's
Git history, set `wt_source_2733` to that upstream repository's absolute
path and run this command from the recovery repository.

```bash
python3 -I build/Test-PatchChain.py --legacy "${wt_source_2733:?Set the local Terminal repository path}"
```

The `lf-menu2` run `20261103-200344…`
and the `lf-menu3` run `20261106-103811…` passed the package build
and Terminal Core tests; the `rmb3` run `20261101-112434…` is the
pre-menu fallback.
The earlier diag2 run is the pre-right-button fallback.

### Current recipe and output

`$VersioningLocalProductVersion` identifies the EXE and DLL as
`1.25.3551.0-local-layoutfix-attn19`. The numeric package version is
`1.25.3551.0`. Use a new destination and keep the existing builds intact.

`-Run` performs the two restores, Release/x64 CascadiaPackage build, Terminal
Core test-project build and tagged `terminalCore` unit tests, with `/m:2` and
separate local logs/exit codes. It does not launch, register or install Terminal
or replace the live runtime. Binlogs stay local because they can contain paths
and environment parameters. Do not run GitHub Actions.

The `test-terminalcore` process has a 120-second limit. A host can stall
on shutdown after the last passing test. A timeout ends the launched test
tree, records `TIMED_OUT` and fails the build. Check the phase logs and
preserve the failed receipt. Run `pwsh -NoProfile -File build/Test-BuildPhase.ps1`
to check output, exit codes and a simulated stall without building Terminal.

Put the reviewed script in a local Windows directory and pass its full Windows
path. RemoteSigned may treat `\\wsl.localhost\Ubuntu\...` as remote and refuse
an unsigned script. Do not change ExecutionPolicy to run it. This does not
authorize unblocking downloaded scripts; verify their provenance/signature
requirements separately.

<a id="5-получить-полный-portable-кандидат"></a>
## 5. Package a complete portable candidate

One EXE is insufficient: matching DLLs, XAML/PRI resources and dependencies
must come from **the same build**. Do not overlay old DLLs on a new release.
`OpenConsole.exe` is the console host, not the tabbed application.

Owner delivery preference (2026-10-28): provide the complete ready runtime
directory, direct EXE link and shortcut. Do not create ZIP deliverables for
ordinary local builds. Use a verified directory output. Creating a public
release archive remains a separate explicitly requested task.
`build/Package-MenuCandidate3-20261106.ps1` is the current `lf-menu3` packager
and pins that build receipt, MSIX, XAML dependency and upstream helpers;
`build/Package-MenuCandidate2-20261103.ps1` packaged `lf-menu2`. The
earlier `build/Package-Rmb3Candidate-20261101.ps1` is the pre-menu fallback, and
`build/Package-LFStableCandidate-20261027.ps1` is the diag2
pre-right-button fallback. Rebind pins from the exact build before packaging a
different run.

For the [current candidate](docs/attn-compact-20261227.md), use
[Package-AttnCandidate19-20261227.ps1](build/Package-AttnCandidate19-20261227.ps1). Keep
`PackagePreflight.ps1` and `Test-EmbeddedIcon.ps1` beside the pinned package
script. Supply the reviewed square ICO through `-ExpectedIcon` if the original
directory structure is unavailable. Select exact MSIX and XAML AppX inputs from the
same build. Never pick the first match. Use the read-only plan first. `-Run`
reserves a new directory, unpacks the verified MSIX, invokes the pinned
upstream distribution helper with `-TerminalLayout`, verifies icon group 101
and records the inventory. Only then add the reviewed settings separately.
Exercise an isolated copy using [Test-TabBlink.ps1](build/Test-TabBlink.ps1)
with `-Outline -Edge` in all four modes. Run the separate `-Outline -Palette`
checks in both themes. Repeat the two palette checks and the active-tab
check with `-Maximized`. Run `-ProjectTitles` on its own. Run `-Edge -Compact` separately.
Follow the [Windows smoke procedure](docs/attn-compact-20261227.md#windows-smoke)
for these and [Test-WaitingWindows.ps1](build/Test-WaitingWindows.ps1).
Use a new package receipt hash for every candidate.
See [shortcut guidance](assets/README.md).

Every package recipe runs [the shared check](build/PackagePreflight.ps1)
before extraction or destination creation. It checks both the Terminal MSIX
and XAML dependency for private data. Do not call the upstream ZIP helper
directly. Rebind a new recipe to a new run instead of changing historical
input hashes. Keep older paste and attention packagers tied to their own builds.

Native-error propagation is mandatory and scoped to the package script, without
changing the PowerShell profile. In the base chain, `Merge-PriFiles.ps1` does
not check `MakePri.exe new`; a later successful tar can hide its failure.
Checking only `$LASTEXITCODE` after the outer script sees the last native exit,
not every phase. See
[`$LASTEXITCODE`](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_automatic_variables#lastexitcode)
and [`$PSNativeCommandUseErrorActionPreference`](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_preference_variables#psnativecommanduseerroractionpreference).
Inspect the new tag's complete helper chain for local overrides/error handling.
A ZIP's presence does not establish valid resources.

Historical proof, 2026-09-15, PowerShell 7.6.6: the actual base
`Merge-PriFiles.ps1` continued after a stub tool exited 23 in the old mode;
a subsequent native success yielded 0. The new mode stopped at the first failure;
the exit-0 control passed. This was an isolated error-contract probe, not a
Terminal rebuild or Windows UI smoke. The historical ZIP was unchanged.

With only an `AppxManifest.xml` layout, the base helper accepts
`-TerminalLayout` instead of `-TerminalAppX`; it returns a temporary directory,
not a ZIP in `-Destination`. Verify the returned path and move the complete
result to a new candidate folder. Do not run a lasting installation from TEMP.
If the helper changes/disappears, rederive supported upstream packaging instead
of assembling an incomplete file set manually.

Extract separately, verify `.portable` and copy only the current JSON before
launch. Name the directory for the new version (`WT-Layout-Fix-<version>`);
do not rename or overwrite the old installation.

<a id="повторить-текущую-проверку-clipboard-кандидата"></a>
### Reproduce the clipboard candidate checks

For a checkout with restored dependencies, use
[build/Test-ClipboardImage.ps1](build/Test-ClipboardImage.ps1) and
[build/Package-ClipboardCandidate.ps1](build/Package-ClipboardCandidate.ps1).
Copy those scripts, `build/PackagePreflight.ps1` and
`build/clipboard-image-smoke.cpp` to one local Windows directory.
The current header smoke requires patch 11 for `quotePath` and `framePaste`.
For the earlier three- or seven-patch builds use the historical test script
and C++ witness from commit `ef3e101`.
The test compiles the **production headers from SourceRoot**, including
CF_HDROP enumeration. It does not change the clipboard. Optional `-ReadClipboard`
reads the current bitmap and retains a local PNG; no bitmap means failure.

`Test-ClipboardImage.ps1` defaults `-VsInstallPath` to the VS 2022 Build Tools
directory. Pass the installed path when using another Visual Studio version.
Use a new output directory on local NTFS; the helper sets both PowerShell's
location and the process working directory there before entering the VS shell.
This also prevents `cmd.exe` from inheriting a WSL UNC working directory.

For the current `v1.25.3551.0` source with VS 2026 Build Tools, pass its install
path explicitly:

```powershell
.\Test-ClipboardImage.ps1 -SourceRoot 'C:\Users\Pavel\Source\terminal-v1.25.3551.0' -OutputDirectory 'C:\Users\Pavel\AppData\Local\TerminalLayoutFix\ClipboardSmoke\WT-v1.25.3551.0-new' -VsInstallPath 'C:\Program Files (x86)\Microsoft Visual Studio\18\BuildTools'
```

The 2026-10-27 header smoke passed against an earlier 1.25.2733.0 source without `-ReadClipboard`;
the exact log and result are in the [dated report](docs/upgrade-20261026.md).

Package a fresh MSIX through the verified recipe in section 5.
The older `Package-ClipboardCandidate.ps1` recipe below consumes
an F5 layout prepared by `_WTPrepareUnpackagedLayoutForRun`; the CLI package
build alone does not produce its `_xaml` directory and merged resources.

After smoke passes, build `src\cascadia\WindowsTerminal\WindowsTerminal.vcxproj`
in the VS developer shell with `/t:Build /p:Configuration=Release /p:Platform=x64`
and `/p:SolutionDir=<absolute checkout path ending in \>`; stop on nonzero
`$LASTEXITCODE`. A fresh checkout first needs section 4 dependencies. The package
helper does not build them.

This historical example targets the old `v1.25.1912.0` checkout; those
source/settings paths are not present on this PC. For the current `lf-menu3`
candidate, use `build/Package-MenuCandidate3-20261106.ps1`.

```powershell
.\Package-ClipboardCandidate.ps1 -SourceRoot 'C:\Users\Pavel\Projects\terminal-layout-fix' -SettingsFile 'C:\Users\Pavel\AppData\Local\Programs\WT-Layout-Fix-1.25.1912.0\settings\settings.json' -Destination 'C:\Users\Pavel\AppData\Local\Programs\WT-Clipboard-New'
```

OutputDirectory and Destination must not exist. Packaging merges this tag's
exact PRI list through the upstream helper with native-error propagation, copies
and hashes the complete runtime, adds proxy/license/portable marker and only the
settings JSON. A package is not proof of a fresh build: bind source, build exit
and output hashes in a separate receipt. Recheck `_WTPrepareUnpackagedLayoutForRun`
when changing tags; never copy its resource list blindly.

<a id="6-проверить-кандидата-до-переключения"></a>
## 6. Accept the candidate before switching

Compare the old working, new official and new patched (if needed) builds with
equivalent JSON copies, tabs and output volume. Product version and FileVersion
are different; record the full EXE path and PID. A new window does not prove a
separate process.

| Check | Acceptance |
| --- | --- |
| 2 → 10 → 20 empty CMD/PowerShell tabs, then Ubuntu | RU/EN causes no multi-second input freeze |
| Ten isolated layout changes with pauses, then a separate rapid series | No accumulating freezes; record the observed maximum delay |
| Change language in Notepad → return to Terminal; switch tabs | No former layout-change freeze |
| Normal workload and scrollback in working tabs | Improvement persists beyond empty test tabs |
| Tab color, light/dark, background/acrylic/opacity, settings reload | Colors update both on ordinary reload and after language changes |
| `+`, Ctrl+N; Ctrl+W on an empty split tab | New Ubuntu in `~`; close the entire selected tab |
| Split, resize, drag tab, search and command palette | No lost panes/focus or new failures |
| Split one pane, run `exit` | The exited pane closes with no visible `ProcessExited` flash; the notice still appears when `closeOnExit: never` keeps the pane |
| Fresh `codex`, `codex resume`, Claude | Type/paste `перевари тест`, Latin text and Ctrl/Shift+Enter correctly |
| Numpad decimal in Claude/Codex with Num Lock on | RU comma, EN period; Ubuntu keeps `compatibility.kittyKeyboardMode: false` |
| Fresh PrintScreen screenshot; 1 and 3 Explorer images (spaces/Cyrillic); text in each TUI | Every image attaches once, in order; text and single-image paste still work |
| Normal exit/relaunch after saving work | Expected tabs/panes return; agents must be started again |

Keep `CODEX_TUI_DISABLE_KEYBOARD_ENHANCEMENT=1` during comparisons.
Removing it is a separate experiment after acceptance; a newer Terminal does
not prove a Codex fix. Do not submit test text to agents.
A zero build exit does not replace any manual acceptance check.

<a id="7-переключить-запуск-и-оставить-откат"></a>
## 7. Switch launch routing and retain rollback

Only after acceptance, save work, finish the necessary agents and close old
windows normally. Copy private state while the candidate is closed; verify
restoration again. If incompatible, keep the candidate's clean state and the
original backup; do not hand-edit state. Launch and pin the new EXE.

**HCA routing follows by itself (2026-12-22).**
`_wt_resolve_terminal()` in
`~/hca-system-v3/modules/zsh/terminal/81-wt-split-panes.zsh` follows the current
portable runtime inside a Windows Terminal session and records it in
`~/.hca/wt-last-terminal.txt`; outside Terminal, channel `layout-fix` uses that
record. Only builds under `%LOCALAPPDATA%\Programs` count, and a candidate that
was only installed is never recorded. The literal `lf-menu3` path is the last
resort: before removing that build, update the resolver path,
`tests/test-wt-commands.sh` and the HCA runbook together. Do not hide new binaries in a folder bearing an old version.

For an official **installed** Preview/Stable package, set
`settings.windows_terminal_channel: preview` or `stable` in HCA
`config/workspaces.yaml`. These packages have separate JSON files: reconcile
settings through the UI/reviewed diff. Taskbar pinning does not change HCA routing.

After an HCA routing edit, run `tests/test-wt-commands.sh`, then
`source ~/.zshrc` and `wt-doctor` in a free Zsh.
Check `atreno`: one tab and one pane in the selected Terminal, no extra windows.

Rollback: close only new/test sessions normally, restore the prior HCA channel/
path and shortcut to the preserved EXE, and use the original settings copy.
Do not feed state migrated by a new release into the old one without verification.
Routing rollback requires no Windows/WSL restart.

<a id="8-зафиксировать-новую-резервную-копию"></a>
## 8. Record a new recovery release

Record the exact upstream tag/SHA, patch diff/SHA256 (or `patch not needed`),
tool versions, build/test exits and separate manual acceptance.
The reviewed release contains the complete runtime, licenses, current JSON and
instructions. Exclude state, screen buffers, dumps, traces, credentials and binlogs.
The new tag/ZIP/SHA256/manifest must describe the **actual new archive**.
Verify extraction, inventory, sizes and hashes before publication.

`build/original-build-receipt.json` and `build/recovery-manifest.json` belong
to historical `layout-fix.1`; do not modify them for a configuration commit.
Use a separate receipt/manifest for a new release and update README links.
Do not replace an old published asset or reuse old manual acceptance as proof
for changed runtime bytes. An archive of the already accepted build may retain
that acceptance only with exact runtime identity and an explicit settings diff;
archive extraction/hash validation still does not prove a clean-Windows launch.
Pushing a Git commit does not publish a ZIP.

`layout-fix.2` records the accepted multi-file runtime and reviewed URL-enabled
JSON in `build/release-receipt-layout-fix.2.json`. Its separate
`build/recovery-manifest-layout-fix.2.json` inventories the exact archive.
Keep both new receipts immutable after publication, like the older ones.

Before using `build/Package-ClipboardCandidate.ps1`, use a clean build layout.
The script refuses an existing `WindowsTerminal/settings` directory before
merging resources or creating a candidate: a previously launched portable tree
can contain private tabs and buffers. Do not delete live state to satisfy this
check; select a clean build output instead. Only the explicitly reviewed
`SettingsFile` belongs in the candidate.

Offline regression (PowerShell 7.4+, synthetic files, no build or app launch):

```powershell
pwsh -NoProfile -File .\build\Test-PackageClipboardCandidate.ps1
```
