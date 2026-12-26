# Shared waiting shortcut in lf-attn13

Use **Terminal LF Attn13 1.25** or either of the [two monitor shortcuts](#two-monitors)
for a new session. All three keep the [Attn12 signals](attn-edge-20261226.md#reading-the-strip),
the selected tab outline, the green completion check and independent settings.
Existing windows keep their original binaries. This is a local Release/x64
candidate. The published recovery archives are unchanged.

## Jump to a question

Press **Ctrl+Alt+J** to reveal a waiting pane and scroll it to the bottom.
If you are in another application, the last active pane comes first when it
is waiting. In Terminal, repeated presses continue from the current pane
through the rest of the window, then later windows of the same process,
then the next running role in the ring **main → left → right → main**.
The search wraps to earlier windows and panes. A sole waiting pane can be
revealed again. **Ctrl+Shift+J** stays in the current window.

When nobody is waiting, a foreground member stays in place. From another
application the registered instance can come forward on its own monitor.
An unanswered probe is never taken as permission to open a new window.
If the old build or another app owns Ctrl+Alt+J, Windows sends the shortcut
there. There is no need to interrupt a running session. After the holder
exits, a waiting instance retries on activation, on a peer's release and
within about two seconds of a collision while its UI is responsive.
A frozen **holder** cannot dispatch a key until it recovers or exits.

## Two monitors

Use the reviewed [settings](../settings/settings.json) and these exact
paths under `%LOCALAPPDATA%\Programs` for the default Ctrl+Alt+J binding.

| Role | Desktop shortcut | Executable relative to Programs |
| --- | --- | --- |
| Main | Terminal LF Attn13 1.25 | `WT-Layout-Fix-1.25.3551.0-lf-attn13\terminal-1.25.3551.0\WindowsTerminal.exe` |
| Left | Terminal LF Attn13 — Левый | `WT-Layout-Fix-1.25.3551.0-lf-attn13-dual\Left\WindowsTerminal.exe` |
| Right | Terminal LF Attn13 — Правый | `WT-Layout-Fix-1.25.3551.0-lf-attn13-dual\Right\WindowsTerminal.exe` |

Pin the two side shortcuts independently. Each has its own icon, executable
and [saved layout](attn-completion-20261226.md#two-monitors). Opening one
does not require the other. The default global waiting shortcut is disabled
in elevated instances, packaged installations and unrelated copies. Keep
the `waitingPane` action with desktop and monitor set to `any` and visibility
toggle off. Check debug output for an exclusion message if moving a copy.
A nonproduction key can exercise the same layout under a different parent.
The smoke test uses a unique temporary root and Ctrl+Alt+Shift+F24.

To roll back, launch an earlier shortcut. If needed, use `wt` inside that
runtime to select it for future external launches. No migration of live
panes, taskbar pins or individual settings is required.

## Implementation

[Patch 28](../patches/v1.25.3551.0/28-shared-waiting-hotkey.patch) builds
on the [local selector](attn-edge-20261226.md#go-to-a-question). The
registered instance probes its siblings concurrently. A window property
advertises the chord and registration state. Peers check the executable
path, Windows session, user, logon, elevation and integrity. The protocol
sends handles, numeric IDs, flags and activation times. It carries no
titles, command lines or pane text.

The UI visits panes on posted messages. A missing reply costs one shared
150 ms probe interval. The holder allows one outstanding handoff, with a
350 ms overall selection deadline. A receiver rechecks its local wait and
claims a single-use ticket before activation. Only the claim uses synchronous
cross-process messaging in the protocol, bounded to 45 ms. These budgets
do not guarantee a particular end-to-end Windows focus latency. Settings
reload cancels active selection and unregisters only acquired bindings.

## Windows smoke

Use a verified package on an unlocked desktop, with PowerShell 7.4 or newer.
Run the checks sequentially. The group check uses the Windows .NET Framework 4
compiler for a temporary console client and creates four temporary
processes, including a nonmember, with synthetic tabs and split panes.
It briefly pauses one of its own UI threads and terminates its own
temporary shortcut holder to exercise takeover. It posts WM_HOTKEY to
the test controller without generating system keyboard input.

```powershell
$package = Join-Path $env:LOCALAPPDATA 'Programs\WT-Layout-Fix-1.25.3551.0-lf-attn13'
$probe = @{ PackageDirectory = $package; ReceiptSha256 = '9d442a729d9a9becc170210ce475ba841140d81bfcea9f13fecf66010be9bde1' }
.\build\Test-WaitingWindows.ps1 @probe
.\build\Test-WaitingWindows.ps1 @probe -Run
.\build\Test-TabBlink.ps1 @probe -Run -Outline -Edge
.\build\Test-TabBlink.ps1 @probe -Run -Outline -Edge -Active
.\build\Test-TabBlink.ps1 @probe -Run -Outline -Edge -Completion
.\build\Test-TabBlink.ps1 @probe -Run -Outline -Edge -Jump
.\build\Test-MonitorPair.ps1 @probe -Run
```

For a fresh pair only, review the first command's proposed locations before
creating shortcuts. Use the same package and receipt as above.

```powershell
$pair = @{ Destination = "$package-dual"; Name = 'Terminal LF Attn13' }
.\build\New-MonitorPair.ps1 @probe @pair
.\build\New-MonitorPair.ps1 @probe @pair -Run
```

## Attn12 follow-up measurements

On the isolated Attn12 copy, failed and stuck signals each pulsed red in
32 frames across 31 signal updates. A simultaneous dialog retained
question priority. All 61
post-visit samples stayed lit and 13 cleared samples restored the project
color. A compact 66 px tab still showed a 24 px signal.

With 40 tabs on a 2560 px screen, all ten visible waiting edges agreed
within each of six frames and showed six different intensities across
those frames. All six frames after visits showed solid amber. With the
first ten waits offscreen, the ten sampled idle headers stayed unchanged.
The following means use three four-second samples of WindowsTerminal.exe
CPU time per phase as a percentage of one logical CPU. They exclude the
child shells and GPU. Idle measurements varied substantially on the shared
host, so these numbers cannot establish a speedup.

| Visible waits among 40 tabs | Idle | Pulsing | Visited |
| --- | ---: | ---: | ---: |
| Attn11, 10 | 0.65 | 6.76 | 0.91 |
| Attn12, 10 | 3.37 | 2.34 | 2.34 |
| Attn11, 0 (10 offscreen) | 2.99 | 6.63 | 1.30 |
| Attn12, 0 (10 offscreen) | 1.69 | 2.85 | 1.04 |

The tooltip and drag of a tab with a steady error still need a manual
check. Synthetic pointer messages did not produce a visible tooltip. The
desktop did not stay idle long enough for a guarded physical pointer test.
Hover over a question and an error, then drag the visited error tab.
Check its elapsed time and verify the red marker stays on the moved tab.

## Build record

The [build recipe](../build/Build-StableCandidate-20261026.ps1) uses the
[28 patches and LF icon](../UPDATING.md) on `v1.25.3551.0` at
`b0ed9a1e1dbf715edf6f9188882cea3901037a51`. The [packager](../build/Package-AttnCandidate13-20261226.ps1)
pins this run. Rebind the input hashes before packaging a different run.

| Item | Value |
| --- | --- |
| Product version | `1.25.3551.0-local-layoutfix-attn13` |
| Build run | `20261226-192001-32d03f7509ed41f697a9b4332f73ebd4` |
| Patch 28 SHA-256 | `9d94c21d93a0b3b76386e8f976af62c3cb380aadc3f74cf978af367c7b4d3754` |
| Build receipt SHA-256 | `0dd7e5d597dbb80dd4d2a253e0f3018baf87b20253144be6af8b6e5d1a68314b` |
| MSIX SHA-256 | `87798c01f4e44667c25e87470dcb010d34f05de6a626d3566a619ecef886a013` |
| Package receipt SHA-256 | `9d442a729d9a9becc170210ce475ba841140d81bfcea9f13fecf66010be9bde1` |
| WindowsTerminal.exe SHA-256 | `89f0bc69816fe62680f6c9c4ea610ad1582c3a7bcbcd2c4b40deb5e997bae4ee` |
| TerminalApp.dll SHA-256 | `f195cdcb3faa445a88c548745591c25077dd33de2c6390ac5e378223ee532d1e` |
| Microsoft.Terminal.Control.dll SHA-256 | `7fb83ee8b7624677d1ca87545f607ce33aac897c0ffe5ec274713c458686ccc1` |
| Reviewed settings SHA-256 | `8d7cb1d0be28e6999413ede24598d96e8e2f8098bff8aea1f4d110ec87348c14` |

The patch replay matched 55 source and icon hashes. All 57 Terminal Core
tests passed. The Release/x64 build emitted 134 warnings, with no new
warning messages compared with Attn12. The extracted native tests passed
49 signal checks, 8 local navigation checks and 12 group checks. The group
test compared the native selectors against a flat reference for each of
4,096 wait masks, 12 starting panes and both foreground states.

## Observations on Windows

The test started Left first, then Right and Main. A fourth, unrelated
copy used the same temporary binding. With only that copy waiting, the
two foreground members kept focus in their respective cases. From the
outsider the holder came forward. Bounds and minimize state matched in
all three cases. A sole waiting tab in the minimized right window was
then restored on its original monitor.

Two complete rounds visited all twelve synthetic panes in order across
six member windows, including split panes. The 24 observations took
29–94 ms each (median 31.5 ms) from the harness dispatch to the expected
foreground window and title. The harness polls every 25 ms. These are
measurements from one run. A nonholder paused for
120 ms resumed in time to respond. With a 600 ms pause the other window
was already active before the paused thread resumed. After a simulated
holder crash, Main took over in 579 ms. Rebinding and restoring the key
transferred ownership again. Normal exit left one functional member.

The harness uses Terminal's own named-window command to establish a
starting position. It sends no setup command during the measured jump.
It checks the foreground handle and active pane title after navigation.
It does not force the OS to refuse a foreground grant, identify which
activation path Windows took or simulate physical modifier release.
The first real Ctrl+Alt+J in daily use remains an owner acceptance step.

All four tab checks passed with the outline and signal edge enabled.
The pulse stayed synchronized in 24/24 samples, project colors remained
fixed and the selected tab left history at the same line in 110 samples.
The split-pane jump retained its own project color in all 37 samples.
The monitor check observed separate maximized windows and taskbar buttons.

One initial completion trial still showed a badge at expiry. That trial
did not measure foreground focus. Another trial stopped on an outline
mismatch and a later one measured foreground in just 6/24 samples.
The completion probe now opens its own named window and visits its
tab through Terminal's window command. It verifies actual foreground
focus through delivery and expiry. The focused run passed with 25/25
foreground samples, 14/14 selected badges, 0/11 after expiry and 12/12
deferred completions. A check in an unfocused pane can persist until
the next visit. The packaged binaries were unchanged throughout.

All 55 packaged files matched the receipt in each installed directory.
The main settings matched the reviewed file byte for byte. Left and Right
differed only by the expected initial position. All three shortcuts used
the expected executable, icon and product version with no extra arguments.

The production chord was already registered when checked before opening
the installed trio (Windows error 1409). That result does not identify the
holder. Existing sessions were left open. The smoke uses a different chord
under a test root, so it leaves the production path check, keyboard delivery
and Windows foreground permission on a physical keypress for acceptance.
