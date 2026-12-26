# Selected tab outline in lf-attn10

On 2026-12-26 the owner chose **Б** from the [interactive comparison](Terminal-LF-active-tab.html).
Download the HTML and open it locally. All four rows switch together.
The first row shows the old brightness cue, А uses an adaptive stroke,
Б combines a white outer edge with a dark line and В uses a top bar.
The tab colors, agent marks and blinking in the comparison are simulated.
It needs no server, libraries or live sessions.

## Native behavior

[Patch 24](../patches/v1.25.3551.0/24-selected-tab-outline.patch) draws
two nested borders along the top and sides. The white outer stroke is
2 device-independent pixels wide with an 8-unit corner radius. The inner
stroke is 1 unit wide in `#0B0D12` with a 6-unit radius. Both stay open at
the bottom. High contrast uses the Windows window text and background colors.

The overlay follows selection, including when a tab is loaded again. It
does not receive pointer events. It uses the center column of the WinUI
2.8.4 `LayoutRoot` grid, leaving the native tab background, title, padding,
icon and close button in place. A different template root or column count
skips the overlay. Selection requires no timer or scan of other tabs.
[Agent completions](attn-completion-20261226.md#signal) and
[attention reminders](attn-reminders-20261226.md) keep their existing signals.

## Windows smoke

Use a verified local copy on an unlocked Windows desktop with PowerShell 7.4+
and the pointer away from the tab row. The first command verifies the inventory.
The next two use isolated windows and synthetic events. `-Outline` checks for
the white-to-dark transition on three sides and its absence at the bottom,
including after selection moves. Older candidates can still run without it.

```powershell
$package = Join-Path $env:LOCALAPPDATA 'Programs\WT-Layout-Fix-1.25.3551.0-lf-attn10'
$sha = '882ba672d0c53f9a6f34175ca76554479d310ec98b41541196133065f97e0a07'
$probe = @{ PackageDirectory = $package; ReceiptSha256 = $sha }
.\build\Test-TabBlink.ps1 @probe
.\build\Test-TabBlink.ps1 @probe -Run -Outline
.\build\Test-TabBlink.ps1 @probe -Run -Outline -Completion
```

## Verification

- Replaying all 24 patches and the square icon from the pinned tag matched
  all 51 source hashes. The 25 focused C++ checks passed. The Windows build
  recorded `BUILT_AND_TESTED` with 57 of 57 Terminal Core tests, including
  `TerminalApiTest::AgentCompletion`. No tests in that selection were skipped.
  The package build logged 134 warnings and zero errors. All warning messages
  also appeared in the previous attn9 build.
- The offline regression covered 13 pinned recipes and the separate layout
  packager. All 55 runtime files and nine icon frames matched. The ordinary
  shortcut uses the embedded LF icon and the original settings snapshot.
- The attn9 control failed the new check with all three edges missing.
  Both Windows probes passed on attn10. The outline followed the selection
  from yellow to blue, to a regular tab and back to yellow. A straight
  section on blue measured two white pixels, one `#0B0D12` pixel, then the
  original `#31476A` fill. The bottom retained the project color.
- The ordinary and `--tabColor` tabs each showed seven reminder transitions
  after a visit. Both yielded 16 distinct ring measurements while the
  background stayed amber. The synthetic reminder delay was shortened.
  The check appeared in 28 of 28 background samples, cleared on selection
  and expired after a second, focused completion. Requests and errors in
  the other pane took priority. These probes simulate the agent signals.
- A separate 12-tab check exercised matching blues, light and dark colors,
  scrolling to both ends, and closing the selected tab through UI Automation.
  At the wider test size, tab widths matched attn9 at 105 pixels, or 113
  including the selected tab's native flares. The narrower window scrolled
  with 100-pixel tabs. The images below show only the synthetic tab strip.

![The second of two blue tabs is selected](attn10-blue.png)

![A pale tab is selected in the same row](attn10-light.png)

- The two-window probe observed separate maximized processes on DISPLAY1
  and DISPLAY2 and distinct taskbar buttons. Both delivered copies matched
  all 55 files and the reviewed JSON with only `initialPosition` added
  (`-2520,40` on the left and `40,40` on the right).

## Reproduction and delivery

Follow [UPDATING.md](../UPDATING.md) for patches 01–24 and the square LF
icon on `v1.25.3551.0` at `b0ed9a1e1dbf715edf6f9188882cea3901037a51`.
The [build recipe](../build/Build-StableCandidate-20261026.ps1) targets
Release/x64. The [packaging recipe](../build/Package-AttnCandidate10-20261226.ps1)
pins this specific run. Rebind the input hashes for a different build.

| Item | Value |
| --- | --- |
| Product version | `1.25.3551.0-local-layoutfix-attn10` |
| Build run | `20261226-152530-6e19bf0a4dc04423aecb807b15d04e8e` |
| Patch 24 SHA-256 | `c7c34b1887f2f5ca80beb29bb923684af6febda9288f0ef36d101ce31b5cc023` |
| Build receipt SHA-256 | `06a5848c0cd5ee1c04ace054db272acda8ac555e1d9824dd335e5f7d67a80801` |
| MSIX SHA-256 | `823df8e330c1e494e97cf117ba09dede0ce7be6e98acdc06c2e232ac3d506072` |
| WindowsTerminal.exe SHA-256 | `5d55ab55a72f9422e985e49e17bb373e336aea75ef3c54c4610944bb46c35086` |
| TerminalApp.dll SHA-256 | `8b5d8b575c38442b2ed942a0b95f0910523a5179a0831e42445bcd37eb4489df` |
| Reviewed settings SHA-256 | `8d7cb1d0be28e6999413ede24598d96e8e2f8098bff8aea1f4d110ec87348c14` |
| Desktop shortcut | **Terminal LF Attn10 1.25** |

## Two monitors

Use the variables above. Give the pair an explicit name so the shortcuts
are distinct from the existing Attn9 pair. Check the planned monitor
positions and paths before creating the shortcuts.

```powershell
$pair = @{ Destination = "$package-dual"; Name = 'Terminal LF Attn10' }
.\build\Test-MonitorPair.ps1 @probe -Run
.\build\New-MonitorPair.ps1 @probe @pair
.\build\New-MonitorPair.ps1 @probe @pair -Run
```

Pin **Terminal LF Attn10 — Левый** and **Terminal LF Attn10 — Правый**
from the desktop if desired. Each has a separate executable and session
directory. See [monitor placement and saved layouts](attn-completion-20261226.md#two-monitors).
The original shortcuts, releases and live sessions remain in place.

Owner acceptance is pending. Check narrow tabs, hover, drag, switching
windows, and real agent prompts and replies on both displays. To roll back,
open the older shortcuts. If needed, use `wt` in the preferred older runtime
to restore its external launch route. Keep any new sessions separate.
