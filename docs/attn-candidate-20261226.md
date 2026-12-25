# Attention candidate, 26 December 2026

**Built and packaged for local acceptance.** The candidate is separate from
the daily runtime and from the three public archives. It was not launched,
registered or pinned. No launch route or previous settings were changed.

## Reproduce the build

Use [UPDATING.md](../UPDATING.md) with the following inputs.

| Item | Value |
| --- | --- |
| Source | Microsoft Terminal `v1.25.3551.0`, `b0ed9a1e1dbf715edf6f9188882cea3901037a51` |
| Patch set | `patches/v1.25.3551.0` in order, 01 through 20, and `assets/terminal-lf-square.ico` as `res/terminal.ico` |
| Patch 20 SHA-256 | `6f3e8dbdd12e357dc51e85e148754a72de635ac8dbafd8940d011ad7b8790ead` |
| Build recipe | [Build-StableCandidate-20261026.ps1](../build/Build-StableCandidate-20261026.ps1) |
| Run | `20261226-022441-548b3b771c8c45af8a7efcd65f9333a0` |
| Build receipt SHA-256 | `3dff48fd2e661dde71c2302f88a7e9ab3b71ac209457068760006f4372affa34` |
| Product | `1.25.3551.0-local-layoutfix-attn6`, Release/x64 |
| MSIX SHA-256 | `04c37433c225a55d558ed9ce563b2c61be7643d96e9fb9c3287a121d317976a4` |
| Packaging | [Package-AttnCandidate-20261226.ps1](../build/Package-AttnCandidate-20261226.ps1), bound to this run |
| Directory | `%LOCALAPPDATA%\Programs\WT-Layout-Fix-1.25.3551.0-lf-attn6\terminal-1.25.3551.0` |
| EXE SHA-256 | `79ddbcd1c53585f38649000996dbf3ca802cfe0b13cd5cbc52a6d0dda4b36532` |
| TerminalApp.dll SHA-256 | `b65e1812c74f16a54b07c7b0fd2d409b47579599af57baee14bd131ec5c03000` |
| Reviewed settings SHA-256 | `8d7cb1d0be28e6999413ede24598d96e8e2f8098bff8aea1f4d110ec87348c14` |
| Desktop shortcut | **Terminal LF Attn6 1.25** |

The earlier [attn5 record](attn-candidate-20261222.md) covers patches 01–19.
Patch 18 now uses the upstream file modes. Patch 19 carries the exact CRLF
context of IslandWindow.cpp. These repairs reproduce the previous source
bytes. Patch 20 changes two C++ files. It resolves profile shortcuts by
GUID, name or index unless an explicit command overrides the profile. It
also reads each pane state once per attention update, skips the search for
new signals on an unchanged list and uses relative luminance to pick a
contrasting progress ring.

## Checks and acceptance

- Clean tag replay matched all 42 source and icon hashes. Windows verified
  the checkout, version resources and package identity. The build finished
  with `BUILT_AND_TESTED`. Terminal Core passed 56 of 56, no skips.
- The focused C++ checks exercised the selector, Explorer command parsing,
  repeated and changed signals and 256 gray backgrounds using synthetic
  inputs. The native clipboard header smoke passed without reading the
  system clipboard. See the [audit](audits/2026-12-26-0217-project.md).
- All 55 packaged files were verified before adding the reviewed JSON.
  Icon group 101 matched all nine frames for language 1033. The shortcut
  target, icon and empty arguments were checked without launching it.

Owner acceptance remains open. Check Alt+0 and the menu on this exact build,
including a normal tab as a control. Check a gray tab (`#7f7f7f`), a second
waiting pane, repeat signals, tab changes and minimization. Confirm RU/EN
switching with a normal workload, screenshot and multiple-file paste,
right-button paste and left-button controls. A running build may already own
the global hotkey. Do not close active sessions to test this.

For rollback use the prior build's shortcut. Until acceptance avoid running
`wt` in the candidate because it records a new outside-Terminal target.
If already recorded, use `wt` in the previous portable build to select it again.
Keep both settings directories separate.
