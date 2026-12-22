# Attention candidate — 2026-12-22

Local portable build `WT-Layout-Fix-1.25.3551.0-lf-attn3`: the `paste3` patch
set on a newer Stable tag, plus three patches that show which tab and which pane
waits for its user. It is not published and not yet accepted by the owner;
`lf-menu3` stays the daily runtime until then.

## Build and package

| Item | Value |
| --- | --- |
| Upstream tag | `v1.25.3551.0`, commit `b0ed9a1e1dbf715edf6f9188882cea3901037a51` (a tag; no published release on 2026-12-22) |
| Patches | `patches/v1.25.3551.0/01…17`, applied in numeric order |
| Build run | `20261222-215124-50f26a7b34344b90b09c9115a23ef0ff` |
| Status | `BUILT_AND_TESTED`; Terminal Core tests 56 of 56 |
| Product version | `1.25.3551.0-local-layoutfix-attn3` |
| Packager | `build/Package-AttnCandidate-20261222.ps1` |
| Runtime | `%LOCALAPPDATA%\Programs\WT-Layout-Fix-1.25.3551.0-lf-attn3\terminal-1.25.3551.0` |
| Shortcut | Desktop **Terminal LF Attn 1.25** |
| Settings | the live `lf-menu3` JSON of this date, SHA-256 `f062c8553c51532161ccbce8c0ef0400ec13efeeb0deae18936a9255413abfbf`; the repository snapshot is refreshed to it. The menu entry of the unregistered `Ubuntu-Old` is removed; its profile stays, because the Ctrl+Shift+digit chords count profiles |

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
- HCA follows by itself: using `wt` once in `attn3` makes it the launch target
  outside Terminal too.
