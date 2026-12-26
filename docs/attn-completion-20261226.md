# Completed replies on Terminal tabs, 26 December 2026

**lf-attn9** adds a green check with a white outline next to the tab title.
It includes the [waiting tab fixes](attn-reminders-20261226.md).
This is a local Release/x64 candidate. The published recovery archives
and the daily launch route are unchanged.

## Behavior

- An ordinary Codex CLI or Claude Code reply marks its own tab. The
  check stays on a background tab until the user visits it. If the tab
  already has focus, the check clears after three seconds.
- A question or a request for action uses the existing attention protocol.
  Progress, waiting or an error in **any pane** removes the check and
  prevents new checks until the state clears. A subsequent completion
  can show a fresh check. Closing the originating pane clears its mark.
- One mark represents the tab. It carries no message text or count.
  It preserves the project color, title, icon and shortcut bindings.
  Background completions start no timer. A focused tab reuses one timer.
  Switching builds or restarting a window clears the transient state.

## Signal

[Patch 23](../patches/v1.25.3551.0/23-agent-completion.patch) recognizes
only the exact `LF;Done` action under OSC 9001. For a manual test in
a disposable Bash tab use the following command.

```bash
printf '\033]9001;LF;Done\033\\'
```

The parser routes the event through Terminal Core and Control to the tab
that owns the pane. Normal progress at 100%, a bell and a changed title
do not count as completion. An application writing to the terminal can
emit the same sequence. Treat the mark as a notification about a reply,
never as proof that an operation succeeded.

The separate local sender passes a single signal when the completion cue
reaches playback, after any Stop guard. It covers Codex «Сделал», Claude
«Готово» and the short Claude completion cue. It checks the original
process and terminal and skips muted, ambiguous or noninteractive sessions,
tmux and pending requests. Audio retries do not duplicate the check.
The sender is required for automatic notification. It is outside this kit.

## Windows smoke

Use a trusted local package, its reviewed receipt and PowerShell 7.4+
on an unlocked desktop. Keep the pointer off the test tab strip. The
first command with the script verifies the files. Each `-Run` command
opens its own temporary copy with synthetic settings and muted bells.

```powershell
$package = Join-Path $env:LOCALAPPDATA 'Programs\WT-Layout-Fix-1.25.3551.0-lf-attn9'
$sha = '8c9b39123e56be765803ed90c6db930d84fa65bc21e8b097eeb981b2de9f9cb5'
.\build\Test-TabBlink.ps1 -PackageDirectory $package -ReceiptSha256 $sha
.\build\Test-TabBlink.ps1 -PackageDirectory $package -ReceiptSha256 $sha -Run -Completion
.\build\Test-TabBlink.ps1 -PackageDirectory $package -ReceiptSha256 $sha -Run
```

## Verification

- Replaying all 23 patches and the icon from the pinned tag matched all
  50 source hashes. The 25 focused C++ checks passed. The Windows build
  recorded `BUILT_AND_TESTED` with 57 of 57 Terminal Core tests, including
  `TerminalApiTest::AgentCompletion`. No tests in that selection were skipped.
- The package regression checked 12 pinned recipes and the separate layout
  packager. All 55 portable files and nine embedded icon frames matched.
  The delivered copy adds only the reviewed settings file. The shortcut
  target and icon were verified without opening the delivery directory in Terminal.
- The old build showed zero badges in 29 background samples. The new
  [Windows test](../build/Test-TabBlink.ps1) showed the mark in all 28
  background samples and cleared it on the visit. A second signal while
  focused showed the check in 15 of 15 samples and it expired as expected.
  An inactive split pane also signaled. Waiting and error states in the
  other pane won. Ordinary progress, a malformed signal and the idle
  control produced no checks.
- Reminder mode measured seven transitions each on the regular and pinned
  tabs after a visit, with 18 distinct ring measurements on each during
  the steady phase. The test shortens the reminder delay. The separate
  [two-minute measurements](attn-reminders-20261226.md#verification) used attn8.
  The synthetic theme fixes the background under translucent tabs in both
  focus states. The built-in dark theme changed the apparent blue from
  `#2F3E5D` to `#334261` when the window lost focus. This affected exact
  pixel comparisons. The delivered settings remain unchanged.
- The sender passed 225 isolated tests. Separate Windows checks used WSL
  terminals, synthetic agent events and a player process with audio stubbed
  out. Both the staged and installed handlers produced one check per normal
  reply. Each run captured 76 tab-strip samples. The two checks disappeared
  on selection. A request for action blinked amber and the idle control
  stayed clear. The fixtures supplied the owner process identity. Real
  conversations, audio playback and the full desktop workflow remain
  outside this check.

## Reproduction and delivery

Use [UPDATING.md](../UPDATING.md) and the [pinned recipe](../build/Build-StableCandidate-20261026.ps1).
Apply 01–23 to the specified tag followed by the square icon. Keep the
matching application, control, resources and dependencies together.

| Item | Value |
| --- | --- |
| Microsoft Terminal | `v1.25.3551.0`, `b0ed9a1e1dbf715edf6f9188882cea3901037a51` |
| Patch 23 SHA-256 | `2c27e4671f4fccb1f53f288a30327fb39551fab44846d214e50073d4ecab8fd4` |
| Build run | `20261226-035226-e9e7f1f4fab548cfbe90c6343cea1ee7` |
| Build receipt SHA-256 | `4c6a68f103566fea316cdd4a7e9bf8039051f794c4ef35adc576fbdd1c530404` |
| MSIX SHA-256 | `e80822cd4fc35e267bbb6046204319cc422d6942e40056972053c83586340ac2` |
| Version | `1.25.3551.0-local-layoutfix-attn9` |
| Packaging | [Package-AttnCandidate9-20261226.ps1](../build/Package-AttnCandidate9-20261226.ps1) |
| WindowsTerminal.exe SHA-256 | `ff1cc9ea3401fd2ae96644a351fcee63a30e2654ec8f3f3b0632efde1411a4dc` |
| TerminalApp.dll SHA-256 | `0a536186bffb63d0db68844969d1a1a985630d8a93e38d866f23418057781d6d` |
| Microsoft.Terminal.Control.dll SHA-256 | `7957d8cc2a17085a2985776ff44b28b33602dc1cb574dfd3f87e28f7fa40d2cb` |
| Reviewed settings SHA-256 | `8d7cb1d0be28e6999413ede24598d96e8e2f8098bff8aea1f4d110ec87348c14` |
| Desktop shortcut | **Terminal LF Attn9 1.25** |

Owner acceptance remains open. Check a normal reply from each agent and a
real question in everyday use. Keep existing sessions open. To roll back,
use the previous shortcut. Earlier LF builds ignore the signal. If external
launches were switched by running `wt`, run it in the preferred older
portable build to restore that route.

## Two monitors

The optional pair gives each side a separate executable path, settings and
session history. The unpackaged build includes its EXE path in the instance
mutex (`WindowsTerminal/WindowEmperor.cpp`, `HandleCommandlineArgs`). Two
links to the same executable could therefore send both launches to one
process. Each link has empty arguments to avoid requesting extra tabs
when restoring a layout.

The [pair helper](../build/New-MonitorPair.ps1) reads the verified runtime
inventory and the reviewed JSON. It creates fresh folders and adds only
`initialPosition` to each settings file. It leaves all existing sessions,
pins, launch routing and the original build in place. Keep the two ICO files
beside the new folders. The window itself retains its embedded LF icon.

On Windows with two horizontally arranged displays, use PowerShell 7.4+
from the kit root and the `$package` and `$sha` above. Review the positions
before the last command. A new pair needs a new destination and unused
shortcut names.

```powershell
$pair = @{ PackageDirectory = $package; ReceiptSha256 = $sha; Destination = "$package-dual" }
.\build\New-MonitorPair.ps1 @pair
.\build\New-MonitorPair.ps1 @pair -Run
```

Pin **Terminal LF Attn9 — Левый** (teal left arrow) and
**Terminal LF Attn9 — Правый** (purple right arrow) directly from the
desktop. Use **Show more options** if necessary. Launch either or both.
Initial placement uses the monitor work areas measured at creation.
A saved layout takes precedence on subsequent launches. Moving a window
and saving its layout can change its next monitor. For rollback, use the
previous shortcuts. Keep any used pair directory until its separate
sessions have been reviewed.

[Test-MonitorPair.ps1](../build/Test-MonitorPair.ps1) takes the same
`-PackageDirectory` and `-ReceiptSha256`. It verifies plan mode, a collision
on the second shortcut, positions, icons and default shortcut behavior.
`-Run` also opens two temporary windows for about eight seconds. On the
two 2560×1080 monitors, the test observed separate maximized processes on
DISPLAY1 and DISPLAY2 and two taskbar buttons with distinct EXE identities.
Final pinning and pinned icon appearance remain manual checks.

Both delivered copies matched all 55 runtime files and their reviewed JSON
with one added line. To check the last-used side explicitly, use
`build/Test-RuntimeState.sh --initial-position '-2520,40'` for the left
or `build/Test-RuntimeState.sh --initial-position '40,40'` for the right
on this setup. The default comparison remains byte-exact against the
unmodified snapshot.
