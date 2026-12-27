# Claude compaction in lf-attn19

Two light blue arrows move toward each other in place of the tab icon.
They follow the operation in any pane, including a split next to a focused
Codex session. Selecting another tab leaves the arrows on their project.
The project color, label, selection, scroll position and taskbar progress
are independent of this indicator. With Windows animations off the arrows
are static. The change adds no sound.

[Try the offline demo](Terminal-LF-Claude-compact.html). Select **Вопрос**
under Codex, then **Работает** to see a hidden indicator return. Pick **Сжал**
under Claude and **Сжимает** under Codex to check ordinary work. The demo
holds the chosen events until changed. It uses synthetic data and no live
terminal connections. The real application keeps the previous
[waiting and completion rules](attn-edge-20261226.md#reading-the-strip)
and [selection style](attn-dim-20261227.md).

## Signal

The optional sender belongs to the interactive Claude compaction mod.
It reports native manual and automatic compaction as well as dispatch
by the checkpoint and idle paths. An advisory, an armed checkpoint, an
edit that defers the operation, precomputation and subagent compaction do
not start the indicator. A separate Codex session has no sender.

Only two exact payloads are recognized. `ESC` denotes byte 0x1B.
The sender writes a complete sequence to its own Windows Terminal tty.

| Sequence | Behavior |
| --- | --- |
| `ESC ] 9001 ; LF ; ClaudeCompact ; 1 ESC \` | Start or renew this pane for 35 seconds |
| `ESC ] 9001 ; LF ; ClaudeCompact ; 0 ESC \` | Immediately clear this pane |

Spaces between tokens are for readability. A sender refreshes roughly every
10 seconds while active. A stopped sender expires without a completion.
There is one expiry timer per affected tab. The compositor animates the
two arrows over 1.65 seconds. An error or question temporarily replaces
them. A pending completion from another pane can appear when all panes
are idle. The arrows alone never summon the window or enter the list
for Ctrl+Alt+J. Reattaching a pane can require a fresh heartbeat.

Terminal trusts no identity in this signal. Any program writing those bytes
can draw the same temporary badge. No title, transcript, session identifier
or command accompanies it. The portable package does not install a Claude
mod. Without a compatible sender there are no arrows. Earlier LF builds
ignore this signal. The mod honors tab notification opt-outs and skips tmux.

## Shortcuts

For the three portable copies under `%LOCALAPPDATA%\Programs`, use the
following desktop shortcuts. Pin the side shortcuts separately if desired.

| Shortcut | Executable relative to Programs |
| --- | --- |
| Terminal LF Attn19 1.25 | `WT-Layout-Fix-1.25.3551.0-lf-attn19\terminal-1.25.3551.0\WindowsTerminal.exe` |
| Terminal LF Attn19 — Левый | `WT-Layout-Fix-1.25.3551.0-lf-attn19-dual\Left\WindowsTerminal.exe` |
| Terminal LF Attn19 — Правый | `WT-Layout-Fix-1.25.3551.0-lf-attn19-dual\Right\WindowsTerminal.exe` |

**Ctrl+Alt+J** follows the [same order](attn-group-20261226.md#jump-to-a-question)
within the Attn19 trio. The path checks and the window property
`Terminal.LF.Waiting.19` isolate the group from Attn18. Windows gives the
shortcut to one holder at a time. While an earlier build owns the shortcut,
use **Ctrl+Shift+J** in an Attn19 window. Finish existing sessions at your
own pace. Roll back by opening the [Attn18 shortcuts](attn-dim-20261227.md#shortcuts).
Each copy keeps its own settings and saved layout.

## Windows smoke

Use PowerShell 7.4+ on an unlocked desktop with two side-by-side monitors
at 100% scaling. Run sequentially. The first command checks the inventory.
The other probes exercise temporary copies and synthetic inputs. Leave
the foreground on the fixture while checking titles or completion. The group test
uses a private binding and tests the loss of its own temporary holder.
See [how it works](attn-group-20261226.md#windows-smoke).

```powershell
$package = Join-Path $env:LOCALAPPDATA 'Programs\WT-Layout-Fix-1.25.3551.0-lf-attn19'
$probe = @{ PackageDirectory = $package; ReceiptSha256 = 'ecdc9791bf7a47839e3dd8ada3294057e8d66a786d0f545380d6b53a2b3d7378' }
.\build\Test-WaitingWindows.ps1 @probe
.\build\Test-TabBlink.ps1 @probe -Run -Edge -Compact
.\build\Test-TabBlink.ps1 @probe -Run -ProjectTitles
.\build\Test-WaitingWindows.ps1 @probe -Run
.\build\Test-TabBlink.ps1 @probe -Run -Outline -Palette dark
.\build\Test-TabBlink.ps1 @probe -Run -Outline -Palette light
.\build\Test-TabBlink.ps1 @probe -Run -Outline -Palette dark -Maximized
.\build\Test-TabBlink.ps1 @probe -Run -Outline -Palette light -Maximized
.\build\Test-TabBlink.ps1 @probe -Run -Outline -Edge
.\build\Test-TabBlink.ps1 @probe -Run -Outline -Edge -Active
.\build\Test-TabBlink.ps1 @probe -Run -Outline -Edge -Active -Maximized
.\build\Test-TabBlink.ps1 @probe -Run -Outline -Edge -Completion
.\build\Test-TabBlink.ps1 @probe -Run -Outline -Edge -Jump
.\build\Test-MonitorPair.ps1 @probe -Run
```

For a new pair only, review the plan before creating the two side shortcuts.

```powershell
$pair = @{ Destination = "$package-dual"; Name = 'Terminal LF Attn19' }
.\build\New-MonitorPair.ps1 @probe @pair
.\build\New-MonitorPair.ps1 @probe @pair -Run
```

### Measured on Windows

At 100% scaling in a disposable four-tab fixture, the two moving arrows
occupied 15–19 pixels across. The first interval showed motion in all 13
samples per tab. Selection stayed on the fourth tab. No sampled project
fill changed. A background sender without an end was visible in 27/27
samples before expiry and 0/14 afterward. The split sender's arrows
disappeared in all 38 question/error samples, returned above ordinary
progress and gave way to a deferred sibling check in all 15 final samples.

The same fixture also passed with the regular tab running a temporary
WSL test process that invoked the installed Python sender on its own
Windows Terminal tty. That tab showed arrows in 13/13 samples during
compaction and 0/16 after the end. Separate mod tests exercised the
manual, native automatic, checkpoint, idle, cancellation, renewal and
subagent paths. The WSL fixture simulated the operation. No live model
conversation was compacted for acceptance.

The outline, inactive fills, Light and Dark palettes, maximized and
restored window checks passed. The first maximized Light run lost the
required window state. Two completion runs lost focus. Unmodified
repeats passed, including 26/26 foreground samples for completion.
A selected tab in scrollback kept the same line across 112 samples in
each window mode. Waiting edges aligned in 24/24 samples. Reminder,
navigation, title, rename, two monitors, two taskbar buttons and group
takeover checks passed. All three installations matched all 55 package
entries and their reviewed settings. Other scales, a live switch of the
Windows animation setting and daily use remain unverified.

Replaying all 34 patches and the icon matched 57 source hashes. Terminal
Core passed 58/58, including the new parser test. There were 135 package
warnings, one more than in Attn18. LNK4068 defaulted to x64 for the
Settings Model library. The installed PE headers for WindowsTerminal,
TerminalApp, Control and Settings Model all report AMD64.

## Build record

The [numbered patches 01–34 and square icon](../UPDATING.md)
apply to `v1.25.3551.0` at `b0ed9a1e1dbf715edf6f9188882cea3901037a51`.
The [pinned packager](../build/Package-AttnCandidate19-20261227.ps1) checks
the build receipt and MSIX for this local Release/x64 run. A new run
requires fresh hashes. Published recovery archives remain unchanged.

| Item | Value |
| --- | --- |
| Product version | `1.25.3551.0-local-layoutfix-attn19` |
| Build run | `20261227-190258-0f9ac55c8e544902b6beae5c77937f4b` |
| Patch 34 SHA-256 | `7646ec231d726be7a6fcb4de00ed604e4454997e3aa0a17dd412cc6803823188` |
| Build receipt SHA-256 | `eff62db5f63bc127c73b5c445e8f1c3ccc331c1a6b9ece3db7be5c75c696dc3b` |
| MSIX SHA-256 | `fdd0d6886aea11f1b77fb6452a942b6711ec89844c2d978446605ffe2a1359b7` |
| Package receipt SHA-256 | `ecdc9791bf7a47839e3dd8ada3294057e8d66a786d0f545380d6b53a2b3d7378` |
| WindowsTerminal.exe SHA-256 | `d64158606c771aa218f1f630d8cd4061118ac739e6d9268ec89c99ed501dccde` |
| TerminalApp.dll SHA-256 | `952df0e37ff7bb340f2d8044f264aca6fd50fd0af567222bd07eaab5604e936c` |
| Microsoft.Terminal.Control.dll SHA-256 | `452ae0cd582cf4fe36aee77f0fb1d3618618dea9f5c09c7394e7ff20f6b6f4ca` |
| Reviewed settings SHA-256 | `8d7cb1d0be28e6999413ede24598d96e8e2f8098bff8aea1f4d110ec87348c14` |
