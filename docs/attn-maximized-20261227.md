# A visible top edge on maximized tabs in lf-attn16

Windows clips the first row of the native tab in a maximized title bar on
the tested monitors. [Patch 31](../patches/v1.25.3551.0/31-maximized-tab-outline.patch)
moves the top of the selected tab frame down by 2 DIPs in that state.
At 100% scaling one pixel remains visible above the light stroke. The sides
still reach the bottom of the tab. The [Б₂ brushes](attn-soft-20261227.md),
rounded corners, labels, close buttons and pointer targets keep their
previous settings.

## Comparison

These synthetic test tabs were captured on Windows at 100% scaling. Each
image starts at the first visible row of the maximized window.

| Background | Attn15 | Attn16 |
| --- | --- | --- |
| Dark | ![Dark tab without the top stroke](attn15-max-dark.png) | ![Dark tab with the top stroke](attn16-max-dark.png) |
| Teal | ![Teal tab without the top stroke](attn15-max-teal.png) | ![Teal tab with the top stroke](attn16-max-teal.png) |

In Attn15 the window started at Y = −8, the tab at Y = −1 and the monitor
work area at Y = 0. Only the dark inner stroke survived at the top. On
a `#0C0C0C` fill its color was `#0C0D10`. The two sides remained visible.
The [offline style demo](Terminal-LF-active-tab.html) compares the original
styles in an ordinary window. Use the Windows probe below for clipping.

The page passes its maximized state to existing tabs on a transition and
to new tabs as they register. Only the selected tab needs an immediate
frame update. Inactive ones apply their stored inset on selection, including
when WinUI reuses a loaded template. A normal window and tabs outside the
title bar keep a zero inset. No resize loop, polling or new setting is needed.

## Shortcuts

For the three portable copies under `%LOCALAPPDATA%\Programs`, use the
following desktop shortcuts. Pin the side shortcuts separately if desired.

| Shortcut | Executable relative to Programs |
| --- | --- |
| Terminal LF Attn16 1.25 | `WT-Layout-Fix-1.25.3551.0-lf-attn16\terminal-1.25.3551.0\WindowsTerminal.exe` |
| Terminal LF Attn16 — Левый | `WT-Layout-Fix-1.25.3551.0-lf-attn16-dual\Left\WindowsTerminal.exe` |
| Terminal LF Attn16 — Правый | `WT-Layout-Fix-1.25.3551.0-lf-attn16-dual\Right\WindowsTerminal.exe` |

**Ctrl+Alt+J** follows the [same order](attn-group-20261226.md#jump-to-a-question)
within the Attn16 trio. The path checks and the window property
`Terminal.LF.Waiting.16` isolate the group from Attn15. Windows gives the
shortcut to one holder at a time. While an earlier build owns the shortcut,
use **Ctrl+Shift+J** in an Attn16 window. Finish existing sessions at your
own pace. Roll back by opening the [Attn15 shortcuts](attn-projects-20261227.md#shortcuts).
Each copy keeps its own settings and saved layout.

## Windows smoke

Use PowerShell 7.4+ on an unlocked desktop with two side-by-side monitors
at 100% scaling. Run sequentially. The first command checks the inventory.
The other probes exercise temporary copies and synthetic inputs. Leave
the foreground on the fixture while checking titles or completion. The group test
uses a private binding and tests the loss of its own temporary holder.
See [how it works](attn-group-20261226.md#windows-smoke).

```powershell
$package = Join-Path $env:LOCALAPPDATA 'Programs\WT-Layout-Fix-1.25.3551.0-lf-attn16'
$probe = @{ PackageDirectory = $package; ReceiptSha256 = 'd203f1f7a3f5d440bdce9dfc7d41c0fa024bf79c01664bfd1b8b793c568b625b' }
.\build\Test-WaitingWindows.ps1 @probe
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
$pair = @{ Destination = "$package-dual"; Name = 'Terminal LF Attn16' }
.\build\New-MonitorPair.ps1 @probe @pair
.\build\New-MonitorPair.ps1 @probe @pair -Run
```

## Build record

Use [patches 01–31 and the reviewed square icon](../UPDATING.md)
on `v1.25.3551.0` at `b0ed9a1e1dbf715edf6f9188882cea3901037a51`.
The [packager](../build/Package-AttnCandidate16-20261227.ps1) pins this
Release/x64 run. A new build requires new measurements and pins.
The published recovery archives are unchanged.

| Item | Value |
| --- | --- |
| Product version | `1.25.3551.0-local-layoutfix-attn16` |
| Build run | `20261227-090947-e8fcd292be5344329156820d1d538210` |
| Patch 31 SHA-256 | `12fbf5c464c306467852be2e84fe4a7cb382b2a1a0e08ec9299e210720a89091` |
| Build receipt SHA-256 | `621d05278b8b6338bbbe6b7a9d4a1111e1928bbd14ffa8b110fb9849a80e4f9c` |
| MSIX SHA-256 | `92df1a5c255550efeb20c914d4768e9d051d28fe30483e60e1b9570944e6513d` |
| Package receipt SHA-256 | `d203f1f7a3f5d440bdce9dfc7d41c0fa024bf79c01664bfd1b8b793c568b625b` |
| WindowsTerminal.exe SHA-256 | `10dab9e29810346f64e17ee1aa8588f5314bfd6d8b9f0cbaa12c76210e3795db` |
| TerminalApp.dll SHA-256 | `a6f6b4ae17fb405114bdf9b45bc78b2d9e262b3a99cdfc9b9201c905eadf3608` |
| Microsoft.Terminal.Control.dll SHA-256 | `de8041726bd93a89cc7a0b8fe376c5bf97fb79c6b2c26fe1ee40ebd6ceaf12da` |
| Reviewed settings SHA-256 | `8d7cb1d0be28e6999413ede24598d96e8e2f8098bff8aea1f4d110ec87348c14` |

## Verification

* The new maximized launch probe failed on Attn15 with only the top
  stroke missing. Attn16 passed at cold launch, after selecting each of
  four colored tabs, and after restore, maximize and another restore on
  the same tab. Both Dark and Light passed. The Dark probe also passed
  separately on each 2560 × 1080 monitor at 100% scaling.
* The first visible rows on a dark tab were the background `#0C0C0C`,
  the light stroke `#9E9E9E` and the inner stroke `#0C0D10`. A separate
  run without a launch color or palette signal produced the same result.
  The teal tab showed `#0D9488`, `#9ED4CF` and `#0C4341`.
* All eight before/after comparisons of ordinary and restored headers
  were pixel-identical. On the four maximized tabs, changes were confined
  to rows 0 through 9, including the rounded corners.
* The active question and error pulsed while the selected frame stayed
  visible. Scrollback stayed on one line over 112 samples maximized and
  113 samples restored. The two background edges stayed in sync in 24
  of 24 samples. Reminders worked after a visit on both ordinary and
  color-pinned tabs. Jumping preserved the sibling's own color in 36 of
  36 samples. Directory, title, rename/reset and split focus checks passed.
* Replay matched all 57 source pins. Terminal Core passed 57 of 57 tests.
  The build emitted 134 warnings with no new messages relative to Attn15.
  Package checks covered 19 pinned recipes and all nine icon frames.
  All three shortcuts pointed to their own verified copies. Each runtime
  matched 55 package files. The main copy used the reviewed settings and
  the two side copies added only their respective initial positions.
* After two attempts lost foreground focus, the completion fixture kept
  focus in 25 of 25 delivery samples. The badge appeared in 30 of 30
  background samples and 12 of 12 deferred samples. It was absent in all
  11 expiry samples. Waiting and error states retained priority.
* The first group run lost foreground to a window outside the test group.
  The next run passed both rounds across 12 panes in six windows, takeover
  in 519 ms and normal release. The monitor pair probe confirmed two
  independently maximized windows with separate taskbar buttons.

## Acceptance limits

The tests used disposable copies and synthetic input. The group test used
a private shortcut. Physical Ctrl+Alt+J with another holder, real agents,
fractional display scaling and the appearance of High Contrast still need
manual acceptance. The High Contrast template passed the source check.
