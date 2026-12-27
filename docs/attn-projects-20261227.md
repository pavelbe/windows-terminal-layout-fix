# Project tabs in lf-attn15

A tab shows the project of its focused pane. Hover for the original
application title, the existing shortcut and any waiting hint. An agent
can change the title as a task progresses. The header stays put and the
next hover picks up the latest title. Window clients still get the
application title. No conversation files or process list are needed.

[Open the offline comparison](Terminal-LF-project-tabs.html) in a browser.
Use the width slider and turn on the duplicate project. All projects and
tasks in the demo are synthetic. Agent names and status text illustrate
the scenario. The native tooltip uses the title the program supplies.

The selected tab below is the second copy of a project. A question arrived
after the application changed its title. The waiting hint is still visible.

![Project, new task, shortcut and waiting time on Windows](attn15-project-tooltip.png)

At a narrower width, the last tab still shows its `-site` suffix. The first
tab is WSL in a subdirectory of this repository.

![Short labels in a real Windows tab strip](attn15-narrow.png)

## Label rules

* A manual tab name wins. Clear it to follow the active pane again.
  A profile or command with `suppressApplicationTitle` retains its own title.
* [Patch 30](../patches/v1.25.3551.0/30-project-tab-labels.patch) reads
  the directory reported by the shell (OSC 9;9). For example,
  `/home/user/Projects/atlas-site/src` gives `atlas-site`. Nested directories
  keep the same project. Other Linux home paths use the first folder under
  the home directory. A Windows drive or WSL UNC path with a `Projects`
  component works too. Matching is case-sensitive. This is a folder
  convention, independent of Git. A program that never reports a change
  leaves the last known directory in effect.
* Without a usable folder the application title stays visible. A shell
  at its Linux home directory is one example. No attempt is made to
  reconstruct a task when the application supplies only a generic title.
* The second tab with the same project in a window gets ` · 2` and so on
  in visual order. Numbers follow tab moves and changes of project. The
  title spinner does not trigger a scan of all tabs. The layout reserves
  short endings such as `-site` and `-desk` and the copy number before
  shortening the main text. At extreme widths even these can be clipped.
* The [thin outline](attn-soft-20261227.md), [attention edge](attn-edge-20261226.md)
  and [completion check](attn-completion-20261226.md) stay independent of the label.

## Shortcuts

For the three portable copies under `%LOCALAPPDATA%\Programs`, use the
following desktop shortcuts. Pin the side shortcuts separately if desired.

| Shortcut | Executable relative to Programs |
| --- | --- |
| Terminal LF Attn15 1.25 | `WT-Layout-Fix-1.25.3551.0-lf-attn15\terminal-1.25.3551.0\WindowsTerminal.exe` |
| Terminal LF Attn15 — Левый | `WT-Layout-Fix-1.25.3551.0-lf-attn15-dual\Left\WindowsTerminal.exe` |
| Terminal LF Attn15 — Правый | `WT-Layout-Fix-1.25.3551.0-lf-attn15-dual\Right\WindowsTerminal.exe` |

**Ctrl+Alt+J** follows the [same order](attn-group-20261226.md#jump-to-a-question)
within the Attn15 trio. The path checks and the window property
`Terminal.LF.Waiting.15` isolate the group from Attn14. Windows gives the
shortcut to one holder at a time. While an earlier build owns the shortcut,
use **Ctrl+Shift+J** in an Attn15 window. Finish existing sessions at your
own pace. Roll back by opening the [Attn14 shortcuts](attn-soft-20261227.md#shortcuts).
Each copy keeps its own settings and saved layout.

## Windows smoke

Use PowerShell 7.4+ on an unlocked desktop with two side-by-side monitors
at 100% scaling. Run sequentially. The first command checks the inventory.
The other probes exercise temporary copies and synthetic inputs. Leave
the foreground on the fixture while checking titles or completion. The group test
uses a private binding and tests the loss of its own temporary holder.
See [how it works](attn-group-20261226.md#windows-smoke).

```powershell
$package = Join-Path $env:LOCALAPPDATA 'Programs\WT-Layout-Fix-1.25.3551.0-lf-attn15'
$probe = @{ PackageDirectory = $package; ReceiptSha256 = '8d7d8592ce5d5b57c2597ea5ce5b93df76820ebc16be0c540a5e18753d32368f' }
.\build\Test-WaitingWindows.ps1 @probe
.\build\Test-TabBlink.ps1 @probe -Run -ProjectTitles
.\build\Test-WaitingWindows.ps1 @probe -Run
.\build\Test-TabBlink.ps1 @probe -Run -Outline -Palette dark
.\build\Test-TabBlink.ps1 @probe -Run -Outline -Palette light
.\build\Test-TabBlink.ps1 @probe -Run -Outline -Edge
.\build\Test-TabBlink.ps1 @probe -Run -Outline -Edge -Active
.\build\Test-TabBlink.ps1 @probe -Run -Outline -Edge -Completion
.\build\Test-TabBlink.ps1 @probe -Run -Outline -Edge -Jump
.\build\Test-MonitorPair.ps1 @probe -Run
```

For a new pair only, review the plan before creating the two side shortcuts.

```powershell
$pair = @{ Destination = "$package-dual"; Name = 'Terminal LF Attn15' }
.\build\New-MonitorPair.ps1 @probe @pair
.\build\New-MonitorPair.ps1 @probe @pair -Run
```

## Build record

Use [patches 01–30 and the reviewed square icon](../UPDATING.md)
on `v1.25.3551.0` at `b0ed9a1e1dbf715edf6f9188882cea3901037a51`.
The [packager](../build/Package-AttnCandidate15-20261227.ps1) pins this
Release/x64 run. A new build requires new measurements and pins.
The published recovery archives are unchanged.

| Item | Value |
| --- | --- |
| Product version | `1.25.3551.0-local-layoutfix-attn15` |
| Build run | `20261227-062946-6540fbee8f654654ae7003581325e00a` |
| Patch 30 SHA-256 | `2b04304dbf40512817ad2c0a6bc79e6834139b1aa0d4ee7284ef178df06182d0` |
| Build receipt SHA-256 | `c635ec3efd9ab4dd3ed2f709f06cbd5e4b052e6546ef17da98ccbab2708bfe1e` |
| MSIX SHA-256 | `7e227e99f5a14b2a2875de5c00d607b756f291e4e528e054496353bf57dd1fb1` |
| Package receipt SHA-256 | `8d7d8592ce5d5b57c2597ea5ce5b93df76820ebc16be0c540a5e18753d32368f` |
| WindowsTerminal.exe SHA-256 | `35154bcc0df5a6eda6e60f829595356b0718e00002be4df630fbd7744a82cdb6` |
| TerminalApp.dll SHA-256 | `ee2eab27b9857148e7aa41a790752c0a70b81fcd3039bb2a2e9733eb42253b17` |
| Microsoft.Terminal.Control.dll SHA-256 | `555030ac173dbc98005f0e4dddc8cb7af3a19d8e62300f4467031bf229aad610` |
| Reviewed settings SHA-256 | `8d7cb1d0be28e6999413ede24598d96e8e2f8098bff8aea1f4d110ec87348c14` |

## Verification

* The series and icon matched all 57 source pins. The C++ checks passed
  22 folder and suffix cases plus the existing attention and waiting
  navigation checks. Terminal Core passed 57 of 57 tests. The package
  build produced 134 warnings, with no new messages relative to Attn14.
  The package preflight covered all 18 pinned recipes. All nine icon
  frames matched.
* The Windows title probe checked the title and directory independently,
  duplicate numbering, a locked title, a home directory fallback, rename
  and reset actions, and both sides of a split. The test posts its two
  bindings to the focused child of the disposable window only. A separate
  run reported a nested directory through WSL. In a separate pointer test,
  the native tooltip showed the updated task on a background tab and on
  a selected tab with an amber question. The two images above came from
  these isolated runs. The HTML demo passed offline in Chromium at 320,
  390, 1440 and 2560 CSS pixels.
* The outline passed in both themes on four colors. The edges stayed
  synchronized in 24 of 24 samples. Both ordinary and pinned tabs pulsed
  after a simulated reminder. The selected question and error pulsed in
  scrollback while the same history line remained in all 111 samples.
  The other pane's color survived all 36 jump samples. Completion appeared
  in 27 of 27 background samples and 11 of 11 deferred samples. Questions
  and errors retained priority.
* Two rounds across 12 panes in six windows passed. A peer stalled for
  600 ms did not block the target. Another member took over in 578 ms.
  Two independent copies maximized on separate 2560 × 1080 monitors and
  exposed distinct taskbar buttons. Each delivered runtime matched the
  55-file inventory. The main settings matched byte for byte. Left and
  right added only `initialPosition` at `-2520,40` and `40,40`. All three
  shortcuts had the expected targets, icons and working directories.

## Acceptance limits

The probes used temporary copies, synthetic application titles and signals,
and a private group binding. They did not send input to running agents or
test a physical Ctrl+Alt+J against an older holder. Check the names and
hover text in a real session after launching the new build. Previously
opened tabs continue to use their original build. High contrast and
fractional display scaling still need visual acceptance.
