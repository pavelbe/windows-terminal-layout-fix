# Attention candidate — 2026-12-22, updated 2026-12-23

Local portable build `WT-Layout-Fix-1.25.3551.0-lf-attn5`: the `paste3` patch
set on a newer Stable tag, plus patches that show which tab and which pane waits
for its user and open that pane from any program. It is not published and not yet
accepted by the owner; `lf-menu3` stays the daily runtime until then.

## Build and package

| Item | Value |
| --- | --- |
| Upstream tag | `v1.25.3551.0`, commit `b0ed9a1e1dbf715edf6f9188882cea3901037a51` (a tag; no published release on 2026-12-22) |
| Patches | `patches/v1.25.3551.0/01…19`, applied in numeric order |
| Build run | `20261223-010101-855cdb4870114f5eb7fb916bb16dd8be` |
| Status | `BUILT_AND_TESTED`; Terminal Core tests 56 of 56 |
| Product version | `1.25.3551.0-local-layoutfix-attn5` |
| Packager | `build/Package-AttnCandidate-20261222.ps1` |
| Runtime | `%LOCALAPPDATA%\Programs\WT-Layout-Fix-1.25.3551.0-lf-attn5\terminal-1.25.3551.0` |
| Shortcut | Desktop **Terminal LF Attn 1.25** |
| Settings | the live JSON of `lf-attn3` plus the action `User.ShowWaitingPane` and its key, SHA-256 `8d7cb1d0be28e6999413ede24598d96e8e2f8098bff8aea1f4d110ec87348c14`; the repository snapshot is refreshed to it. The menu entry of the unregistered `Ubuntu-Old` is removed; its profile stays, because the Ctrl+Shift+digit chords count profiles |

## What changed

1. Patches 01–13 are the `paste3` set. Three needed new context, and
   `terminal-owned-right-button` was merged with the upstream change for
   GH#20630.
2. `14-attention-tab-blink.patch`: a tab with a pane in OSC 9;4 state 4 (paused)
   or 2 (error) blinks amber or red at full brightness while it is not selected.
   After a visit it stays lit in the background until the state is cleared.
   Stock Terminal shows a tab color at 30 % opacity on an inactive tab.
3. `15-waiting-pane.patch`:
   - a waiting pane that is not the active one gets a 3 px amber or red frame. It
     lies over the padding, so the terminal keeps its size;
   - a further pane that starts to wait makes a visited tab blink again;
   - a new signal flashes the taskbar button when another window has the focus;
   - the action `nextWaitingPane` (Ctrl+Shift+J, also in the command palette)
     goes to the next waiting pane of the tab, then through the following tabs,
     and wraps around.
4. `16-progress-ring-color.patch`: the progress ring takes the tab into account.
   It is amber or red while a pane waits and the accent color otherwise. When its
   contrast with the tab background is under 4.5, it turns black or white. A pale
   track of the same color completes the circle.
5. `17-test-us-layout.patch`: `InputTest::AltShiftKey` turns on the US keyboard
   layout on its own thread (see Build notes).
6. `18-global-waiting-pane.patch`: the action `globalSummon` takes the argument
   `"waitingPane": true`. The settings bind it to Ctrl+Alt+J as
   `User.ShowWaitingPane`; Windows delivers the chord while any program is in front.
   - From another program it opens the window that was used last. If its active pane
     waits, the focus stays there. Otherwise it goes to the next waiting pane, first
     in this window and then in the other windows of the same Terminal process.
   - With the Terminal in front every press goes to the next waiting pane and wraps.
   - A minimized window is restored. When nothing waits, only the window comes up.
   - It sees the windows of its own process only: another Terminal build that runs at
     the same time is not searched.
7. `19-summon-minimized-window.patch`: `globalSummon` takes the foreground after it
   restored a minimized window. Before, the window came back behind the program in
   front and the keyboard stayed there. The stock action did the same in the test.

Any program can send the signal: `printf '\e]9;4;4;100\e\\'` starts it and
`printf '\e]9;4;0;0\e\\'` clears it.

## Checks

A throwaway copy of the packaged runtime ran three tabs with eight panes and was
deleted afterwards. Window captures at 230 ms steps showed the blink, both
colors, the frames and the cleared state. Five calls of the new action through
the menu visited every waiting pane in order and wrapped; the menu showed the
Russian name and Ctrl+Shift+J. The chord itself was not pressed in that run.
That run used the intermediate `attn2` build, which had patches 01–15.

A copy of the final `attn3` package ran 13 tabs: waiting and in progress, each on
white, yellow, light blue, blue, maroon and no color. The captures show the ring on
every one of them, selected, inactive and blinking.

A copy of `attn4` (patches 01–18, never delivered) got Ctrl+Alt+J as real key events
on 2026-12-23, with two windows and seven panes. The key went through four waiting
panes in both windows and wrapped. From another program it kept an active pane that
waits, found one in the same window and in the other window, and only raised the
window when nothing waited. A minimized window came back behind the other program, also
with the stock `globalSummon`; patch 19 answers that.

A copy of the delivered `attn5` package repeated the cases that matter: from another
program to a waiting pane in the same and in the other window, and five times from a
minimized window, three with a waiting pane and two with the stock action. The
window took the foreground every time. The Snipping Tool still opened afterwards.

## Build notes

- The recipe restores packages for `CascadiaPackage.wapproj` only. A solution
  restore also covers the C# WPF samples; their .NET 8 reference packs follow the
  installed SDK (8.0.33) and are absent from Terminal's feed (8.0.31).
- `InputTest::AltShiftKey` resolves `a` with the active keyboard layout and failed
  while the user typed in Russian. Patch 17 sets the layout for the test thread
  only, so the build no longer depends on what the user types in.

## Open

- Owner acceptance: daily use, screenshots and multi-file paste, right-button
  paste, RU/EN switching with many tabs.
- HCA follows by itself: using `wt` once in `attn5` makes it the launch target
  outside Terminal too.
