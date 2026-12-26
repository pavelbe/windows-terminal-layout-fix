# Waiting signals on the selected tab in lf-attn11

A prompt can be below the visible part of the terminal history. In
`lf-attn11`, the selected header keeps pulsing until the pending state
clears. It works with the [double outline](attn-outline-20261226.md).
The header alternates between the signal color and a dark shade of the
project color every 600 ms. Even an orange or yellow header has a clearly
different second phase. The terminal does not scroll to the prompt.

| State | Selected tab | Background tab |
| --- | --- | --- |
| Waiting for input or approval | Amber pulse | Amber pulse until visited, then steady amber |
| Error in any pane | Red pulse | Red alert with the same visit rule |
| Ordinary progress | Progress ring | Progress ring |
| Completion with no other pending work | Green check for three seconds when focused | Green check until visited |
| Request cleared | Project color | Project color |

An unanswered dialog can [blink again in the background](attn-reminders-20261226.md)
when the sender starts another reminder. The [completion signal](attn-completion-20261226.md#signal)
is independent. A question, progress or error in another pane takes priority
over that check. These visual cues require a sender in the terminal session.

The first tab in both snapshots is selected. Its double outline remains
visible through the bright and dark phases. The second tab also has a
pending question. The last tab is idle.

![Selected header in its amber phase](attn11-lit.png)
![Selected header in its dark phase](attn11-dim.png)

## Diagnosis

An audible question confirms only the audio path. The sender also writes
the tab color through OSC 4 entry 264 and the paused progress ring through
OSC 9;4 state 4. A question on an orange project can use a red legacy
color marker. The native signal still follows the progress state, so it
shows amber for a question and red for state 2 (error).

On `lf-menu3`, an explicit `--tabColor` takes precedence over the changing
application color. The small ring may be the only moving element. Use
the version of the process that owns the session when comparing builds.
Opening a new shortcut does not upgrade existing processes. To identify
the EXEs in PowerShell, run this read-only command.

```powershell
Get-Process WindowsTerminal | Select-Object Id, Path
```

A controlled comparison used the same orange launch color, two synthetic
questions in one Claude Code 2.1.358 dialog, the installed hook and its
detached watcher. A local fixture supplied the tool call in an isolated
network namespace. The player was stubbed and the close event simulated.
Only test windows were sampled. The original session's tab selection and
window focus at the time of the question are unknown.

| Build | Pinned background header | Selected header |
| --- | --- | --- |
| `lf-menu3_2` | 0 color changes in 34 samples | 0 in 17 |
| `lf-attn10` | 8 color changes in 34 samples | 0 in 17 |
| `lf-attn11` | 8 color changes in 34 samples | 4 in 17 |

[Patch 25](../patches/v1.25.3551.0/25-active-tab-attention.patch) separates
selection from the background visit rule. It reuses the existing timer.
Repeated progress updates do not restart the pulse. Selection changes also
update the timer for a static error with no further progress frames.
Clearing either phase restores the real tab color. The change requires
no edits to profiles, launch arguments, agent hooks or key bindings.

## Windows smoke

Use a verified local package on an unlocked desktop, with PowerShell 7.4+
and the pointer away from the test window. The first command verifies the
inventory. The three runs use disposable copies and synthetic signals.

```powershell
$package = Join-Path $env:LOCALAPPDATA 'Programs\WT-Layout-Fix-1.25.3551.0-lf-attn11'
$sha = 'fe735aeb1e24b6dee39fbe03007a018b2dfc709d31117e8a6154f192f3d3a9e0'
$probe = @{ PackageDirectory = $package; ReceiptSha256 = $sha }
.\build\Test-TabBlink.ps1 @probe
.\build\Test-TabBlink.ps1 @probe -Run -Outline -Active
.\build\Test-TabBlink.ps1 @probe -Run -Outline
.\build\Test-TabBlink.ps1 @probe -Run -Outline -Completion
```

The active test scrolls only its own window. Each output line has a
distinct background color, so a change of position is visible in the
same samples as the animation.

## Verification on 26 December 2026

- `-Active` caught the previous behavior on attn10. All 29 question
  samples stayed orange. On attn11, 29 samples included seven transitions.
  The visible line stayed at 147 in all 112 samples. A single error frame
  also pulsed. Both resets restored the original color. Ordinary progress
  and idle tabs stayed unchanged.
- The other two modes passed with the outline enabled. Both ordinary
  and pinned tabs blinked again on a simulated reminder after a visit.
  A split pane could signal a question or an error and suppress a
  completion mark. The focused check expired, and a background check
  cleared on a visit.
- With a second test window in front on the other display, the selected
  orange tab showed amber in 16 of 34 samples and the dark shade in 17.
  One sample retained the initial orange. All eight samples after the
  simulated answer were orange.
- The pair test opened separate maximized windows on two 2560 × 1080
  displays and detected two taskbar buttons. Each delivered runtime
  matched all 55 package files. The main settings matched byte for byte.
  The monitor copies added only their respective initial positions.
- All 25 patches and the reviewed icon matched 51 source hashes.
  The focused C++ checks passed. The package build had 134 warnings,
  the same count as attn10, and zero errors. All 14 packaging recipes
  passed the offline preflight checks.
- Terminal Core passed 57 of 57 tests, including `AgentCompletion`.
  After the last test the first TAEF host stalled on shutdown and was
  stopped. The runner returned zero with a shutdown warning. Two repeats
  with the same test DLL exited normally with 57 passes and no warnings.
  The second repeat used the new bounded runner. The timeout was added
  after the build and tested separately with a simulated stall.
  The build receipt and binaries remain unchanged.

## Build and delivery

Follow [UPDATING.md](../UPDATING.md) for patches 01–25 and the square LF
icon on `v1.25.3551.0` at `b0ed9a1e1dbf715edf6f9188882cea3901037a51`.
The [build recipe](../build/Build-StableCandidate-20261026.ps1) targets
Release/x64. The [packaging recipe](../build/Package-AttnCandidate11-20261226.ps1)
pins this specific run. Rebind the input hashes for a different build.

| Item | Value |
| --- | --- |
| Product version | `1.25.3551.0-local-layoutfix-attn11` |
| Build run | `20261226-161837-694cec36338a4223960372e0d6ba8a92` |
| Patch 25 SHA-256 | `3033203b34c7497ff00129bcfc33d07e4906240978ce22ae5793bc6dd299e26b` |
| Build receipt SHA-256 | `3ef4415777564ac62792c16700501d3766a19e9b77b1fcbb1a011ddae0448ac3` |
| MSIX SHA-256 | `e761df33e5049139afb69660aaeba858f61e13d40f41548c946098c570a02336` |
| WindowsTerminal.exe SHA-256 | `8ef6f647d96e74bfc7d3631698e08cf70551817f5b0c472a2aef52e9204975e5` |
| TerminalApp.dll SHA-256 | `504fde7b4e61d415d280473e6cf89f40656f6f0e0a3ae6ffe569d62889bb5f8f` |
| Reviewed settings SHA-256 | `8d7cb1d0be28e6999413ede24598d96e8e2f8098bff8aea1f4d110ec87348c14` |
| Desktop shortcut | **Terminal LF Attn11 1.25** |

## Two monitors

Use the variables above. Select a fresh pair directory and unused names.
Review the positions and paths before the final command.

```powershell
$pair = @{ Destination = "$package-dual"; Name = 'Terminal LF Attn11' }
.\build\Test-MonitorPair.ps1 @probe -Run
.\build\New-MonitorPair.ps1 @probe @pair
.\build\New-MonitorPair.ps1 @probe @pair -Run
```

Pin **Terminal LF Attn11 — Левый** and **Terminal LF Attn11 — Правый**
from the desktop if desired. Each has a separate executable and session
directory. See [monitor placement and saved layouts](attn-completion-20261226.md#two-monitors).
Keep existing sessions open. To roll back, open the older shortcuts. Use
`wt` in the preferred older runtime if its external launch route needs to
be restored. Owner acceptance with everyday prompts is pending.
