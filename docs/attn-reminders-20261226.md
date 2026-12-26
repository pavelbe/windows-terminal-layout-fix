# Waiting tab reminders, 26 December 2026

**lf-attn8** is a local Release/x64 candidate for Windows Terminal. The
[previous candidate](attn-candidate-20261226.md) introduced the contrast,
Explorer and pane scan fixes. The daily build remains separate. No public
archive, launch route or shared agent hook was changed.

## What to expect

- A waiting pane makes its background tab blink at full brightness, even if a
  different pane has focus within that tab. A pause uses amber. An error uses red.
- Visit the tab and leave it. The waiting tab stays lit and its progress ring
  continues to move. The existing watcher calls again for an unanswered
  interactive dialog after two minutes. The tab resumes blinking on the
  next off phase. Answer the question to restore the project color and icon.
- An asynchronous Codex question card and an action requested in a report
  follow the sender's existing policy. A visit stops blinking. These reports
  remain lit until cleared by their sender. Terminal starts no reminder
  countdown of its own.

On `lf-attn6` the watcher resumed alternating the color for an unanswered
question, but the native "seen" flag kept the whole tab amber. In a separate
Windows test the background stayed amber in all 37 reminder samples for
each agent. The two independent blink clocks could also put a faint amber
pulse in the dim half of the native blink.

[Patch 21](../patches/v1.25.3551.0/21-dialog-reminders.patch) tracks the
paused ring values 25, 50, 75 and 100 per pane. Once it has observed all four
with the same steady alert color, a change on the 50 or 100 phase indicates a
reminder. This preserves the paused state used by the waiting-pane shortcuts.
A late timer callback checks focus and state before drawing. The dim phase
uses the last ordinary project color seen on that pane.

In the intermediate `lf-attn7` build a normal tab resumed blinking (24 lit
and 13 dim samples). A second tab launched with `--tabColor` stayed lit
in all 37 samples despite the same sequence of signals. Both accelerated
comparisons advanced the time supplied to the watcher by 125 seconds.
[Patch 22](../patches/v1.25.3551.0/22-sticky-tab-reminders.patch) exposes
the frame palette entry separately through the control. Reminder detection
reads that entry. The existing color priority for display stays intact.
This is a protocol heuristic. An unrelated application sending the same
paused ring pattern and colors can also trigger it.

## Windows smoke

Use a trusted local package and the SHA-256 of its reviewed
`package-receipt.json`. From the kit root on Windows in PowerShell 7.4+
run the verification first. The second command opens a new test window for
about 25 seconds. Keep the desktop unlocked and the pointer off its tab bar.

```powershell
$package = Join-Path $env:LOCALAPPDATA 'Programs\WT-Layout-Fix-1.25.3551.0-lf-attn8'
$sha = '5d56b6955fceeecd6b2dec2c62e2630e5a49aeb35648101e2f6a5b0fe3cf42ba'
.\build\Test-TabBlink.ps1 -PackageDirectory $package -ReceiptSha256 $sha
.\build\Test-TabBlink.ps1 -PackageDirectory $package -ReceiptSha256 $sha -Run
```

[Test-TabBlink.ps1](../build/Test-TabBlink.ps1) copies the verified runtime
inventory into a new temporary directory and creates synthetic settings there.
It selects only its own tabs with UI Automation. It samples the tab strip
in memory and compares the background with the original color. Varying
dark pixel coverage in the icon area on a steady lit background checks
ring motion. A fourth idle tab is the negative control. The synthetic sender
shortens the wait before a reminder. No keyboard injection or clipboard
access is needed. A different package needs its own reviewed receipt hash.

## Verification

- Replaying all 22 patches and the icon from the clean tag matched the
  46 pinned files. All 25 focused C++ checks passed, including the two
  formerly failing pinned color cases. The native run completed with
  `BUILT_AND_TESTED` and 56 of 56 Terminal Core tests, with no skips.
- The package regression covered 11 pinned recipes and the separate layout
  packager. All 55 runtime files and nine icon frames matched. The attn8
  packager removed its temporary MSIX extraction after checking the inventory.
- The Windows smoke failed on `lf-attn7` with zero color transitions in
  27 reminder samples on the pinned tab. On `lf-attn8` both visited tabs
  showed seven transitions each in the same interval. Both stayed fully lit
  in all 21 post-visit samples with 18 distinct ring measurements each. The
  split tab signaled from its inactive pane, including red on error.
  All three tabs reset and the idle control kept its color.
- The 24 watcher tests passed. Real hook functions with synthetic events,
  temporary session data and muted audio generated sequences for a Codex
  async card, Claude's AskUserQuestion, approvals and requests for action.
  Replaying them on Windows produced seven light/dark transitions each
  on the two ordinary tabs and the inactive split pane during the measured
  four-second windows. There were 164 samples at a median step of 140 ms.
  A dim amber lead-in was visible on ordinary tabs in one or two samples
  before the first bright frame. It did not recur within the blink cycles.
- A separate 286-sample run used the actual WSL watcher logic, synthetic
  pending records on fresh ptys and real focus reports with no clock shift.
  The first dim frame was observed 121.44 s after the recorded visit for a
  synchronous Codex question on pinned blue, 121.66 s for a Claude question
  on a normal tab and 121.77 s for a permission dialog on pinned amber.
  All three had 98 steady samples before the reminder, 23 lit and 23 dim
  samples in the return interval, then 15 samples in their original colors.
  Sampling times include terminal and capture latency.

The Windows measurements used separate copies of the packaged binaries with
temporary profiles and muted bells. They tested the visual response with
synthetic agent events. No production conversation, real command approval,
sound playback or taskbar measurement was involved. The delivered directory
has only the verified runtime and the reviewed JSON. The shortcut was
verified without opening it.

## Reproduction and delivery

Use [UPDATING.md](../UPDATING.md) and the [pinned recipe](../build/Build-StableCandidate-20261026.ps1).
Apply 01–22 to the specified tag and use the square icon. Keep all control
and application binaries from the same package.

| Item | Value |
| --- | --- |
| Microsoft Terminal | `v1.25.3551.0`, `b0ed9a1e1dbf715edf6f9188882cea3901037a51` |
| Patch 21 SHA-256 | `e5001e8bd93552819a16f15c02e56f1be6ec14cc65e24272e36c99b1a37783c0` |
| Patch 22 SHA-256 | `a2bf52e0638a308c94c75cc74b332ae3a9339df9a5733cc83650848001cbb304` |
| Build run | `20261226-032621-b547a7d09ee6416ea2947f5652854ffa` |
| Build receipt SHA-256 | `bf9b292a2e636e3ee2eb0fee112ea95c6a155d3d806b39ed25b2a1e69363a2f8` |
| MSIX SHA-256 | `2c6c056fcdfa595820baf63f2dd3bf6f1b62904c9e7b2bbaf75cdf8cba7d0d72` |
| Version | `1.25.3551.0-local-layoutfix-attn8` |
| Packaging | [Package-AttnCandidate8-20261226.ps1](../build/Package-AttnCandidate8-20261226.ps1) |
| WindowsTerminal.exe SHA-256 | `8ffbf11d04d99ea872b973d0a354d8f217cf3433f86910d677debd031804d8a9` |
| TerminalApp.dll SHA-256 | `0a4594656d3e13099857c648dd0d2f13b9993a58e17341726837fe69bf04c24b` |
| Microsoft.Terminal.Control.dll SHA-256 | `c58f8a6f2db15c2e786cc6415f61800c83f046ce09338212fdf8c05a083b9909` |
| Reviewed settings SHA-256 | `8d7cb1d0be28e6999413ede24598d96e8e2f8098bff8aea1f4d110ec87348c14` |
| Desktop shortcut | **Terminal LF Attn8 1.25** |

Owner acceptance is still open. Check the two navigation chords in a normal
workflow, including minimization, a second waiting pane, RU/EN switching,
Explorer and paste. A running build may own the global hotkey. Leave the
working windows intact. Use the previous shortcut for rollback. Running
`wt` in a portable build records that build for launches from outside
Terminal. Use it in the previous portable build to select that version again.
