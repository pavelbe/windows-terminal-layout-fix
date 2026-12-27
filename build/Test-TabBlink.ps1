#Requires -Version 7.4
# Exercise a verified portable candidate on an interactive Windows desktop.
# Only this script's new process is sampled. -Active scrolls its own window.
# No global input, clipboard use or saved screenshots.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$PackageDirectory,
    [Parameter(Mandatory)][ValidatePattern('^[0-9a-f]{64}$')][string]$ReceiptSha256,
    [switch]$Run,
    [switch]$ProjectTitles,
    [switch]$Completion,
    [switch]$Compact,
    [switch]$Outline,
    [switch]$Maximized,
    [ValidateSet('dark','light')][string]$Palette,
    [switch]$Edge,
    [switch]$Jump,
    [switch]$Active
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ($Maximized -and (!$Outline -or (!$Palette -and !($Edge -and $Active)))) {
    throw 'Use -Maximized with -Outline and either -Palette dark/light or -Edge -Active.'
}
if ($ProjectTitles -and ($Completion -or $Outline -or $Palette -or $Edge -or $Jump -or $Active)) {
    throw 'Use -ProjectTitles in a separate run.'
}
if ($Compact -and (!$Edge -or $Active -or $Completion -or $Jump -or $Palette)) {
    throw 'Use -Compact with -Edge in a separate run.'
}
if ($Active -and $Completion) { throw 'Run -Active and -Completion separately.' }
if ($Jump -and (!$Edge -or $Active -or $Completion)) { throw 'Use -Jump with -Edge in a separate run.' }
if ($Palette -and (!$Outline -or $Active -or $Completion -or $Jump -or $Edge)) {
    throw 'Use -Palette with -Outline in a separate run.'
}
if (-not $IsWindows) { throw 'Use an interactive Windows desktop.' }
$base = [IO.Path]::GetFullPath($PackageDirectory)
if ($base -notmatch '^[A-Za-z]:\\') { throw 'Use a local candidate.' }
$receipt = Join-Path $base 'package-receipt.json'
if ((Get-FileHash -LiteralPath $receipt).Hash -ine $ReceiptSha256) { throw 'Unexpected receipt.' }
$items = (Get-Content -LiteralPath $receipt -Raw | ConvertFrom-Json).files
$runtime = Join-Path $base 'terminal-1.25.3551.0'
foreach ($name in '.portable', 'WindowsTerminal.exe', 'TerminalApp.dll', 'Microsoft.Terminal.Control.dll') {
    if ($name -notin $items.path) { throw "Missing $name in package inventory." }
}
foreach ($item in $items) {
    $relative = $item.path
    if ($relative -notmatch '^[\w.{}-]+(\\[\w.{}-]+)*$' -or
        $relative -match '(^|\\)(settings|\.+|[^\\]*\.)(\\|$)') { throw 'Unexpected runtime path.' }
    if ((Get-FileHash -LiteralPath (Join-Path $runtime $relative)).Hash -ine $item.sha256) {
        throw "Unexpected runtime bytes in $relative"
    }
}
$version = (Get-Item -LiteralPath (Join-Path $runtime 'WindowsTerminal.exe')).VersionInfo.ProductVersion
$softOutline = $version -match '^1\.25\.3551\.0-local-layoutfix-attn(14|15|16)$'
$curvedEnds = $version -match '^1\.25\.3551\.0-local-layoutfix-attn(18|19)$'
$darkOutline = $curvedEnds -or $version -eq '1.25.3551.0-local-layoutfix-attn17'
if (-not $Run) {
    Write-Output "Verified $($items.Count) files. Use -Run to open a disposable window."
    exit 0
}

# Render the tab strip and, in -Active, a history marker. Use UI Automation to locate
# the tabs and verify the PID again before selection or sampling.
Add-Type -AssemblyName UIAutomationClient,UIAutomationTypes,System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class TabProbe {
    // Route the fixture-only rename and reset bindings to its own focused child.
    [StructLayout(LayoutKind.Sequential)] public struct Info {
        public int cb, flags;
        public IntPtr active, focus, capture, menu, move, caret;
        public Rect rc;
    }
    [DllImport("user32.dll")] public static extern bool GetGUIThreadInfo(uint thread, ref Info info);
    [DllImport("user32.dll")] static extern bool PostMessage(IntPtr w, uint msg, IntPtr key, IntPtr lp);
    public static void Rename(IntPtr window, uint pid, int key, int scan) {
        var info = new Info { cb = Marshal.SizeOf<Info>() };
        var tid = GetWindowThreadProcessId(window, out uint id);
        if (tid == 0 || id != pid || !GetGUIThreadInfo(tid, ref info) || info.active != window ||
            info.focus == IntPtr.Zero || GetWindowThreadProcessId(info.focus, out uint child) != tid || child != pid)
            throw new Exception("Test child unavailable");
        int flags = (scan << 16) | 1;
        if (!PostMessage(info.focus, 0x100, (IntPtr)key, (IntPtr)flags) ||
            !PostMessage(info.focus, 0x101, (IntPtr)key, (IntPtr)(flags | unchecked((int)0xc0000000))))
            throw new Exception("Can't address test child");
    }
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [StructLayout(LayoutKind.Sequential)] public struct Rect { public int x, y, right, bottom; }
    [StructLayout(LayoutKind.Sequential)] struct MonitorInfo { public int size; public Rect monitor, work; public int flags; }
    [DllImport("user32.dll")] public static extern bool IsZoomed(IntPtr window);
    [DllImport("user32.dll")] static extern IntPtr MonitorFromWindow(IntPtr window, uint flags);
    [DllImport("user32.dll")] static extern bool GetMonitorInfo(IntPtr handle, ref MonitorInfo info);
    public static int WorkTop(IntPtr handle) {
        var info = new MonitorInfo { size = Marshal.SizeOf<MonitorInfo>() };
        if (!GetMonitorInfo(MonitorFromWindow(handle, 2), ref info)) throw new Exception("No test monitor");
        return info.work.y;
    }
    [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr wnd, IntPtr dc, int flags);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out Rect r);
    [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr ctx);
    [DllImport("user32.dll")] static extern IntPtr SendMessageTimeout(IntPtr w, uint msg,
        IntPtr wp, IntPtr lp, uint flags, uint timeout, out IntPtr result);
    public static void ScrollHistory(IntPtr window, uint pid) {
        // WM_MOUSEWHEEL is addressed to the verified fixture even if focus changes.
        var b = Bounds(window, pid);
        int x = (b.x + b.right) / 2, y = (b.y + b.bottom) / 2;
        var point = (IntPtr)((x & 0xffff) | (y << 16));
        if (SendMessageTimeout(window, 0x020A, (IntPtr)((10 * 120) << 16), point,
                               2, 1000, out _) == IntPtr.Zero) throw new Exception("Test scroll failed");
    }
    // Dispatch the test binding only to the fixture's own message window.
    // No keyboard events, global input or changes to the user's shortcuts.
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern int GetClassName(IntPtr w, System.Text.StringBuilder buffer, int n);
    delegate bool Callback(IntPtr window, IntPtr param);
    [DllImport("user32.dll")] static extern bool EnumWindows(Callback callback, IntPtr param);
    public static void Jump(uint pid) {
        IntPtr receiver = IntPtr.Zero;
        EnumWindows((window, param) => {
            if (GetWindowThreadProcessId(window, out uint actual) != 0 && actual == pid) {
                var name = new System.Text.StringBuilder(256);
                if (GetClassName(window, name, name.Capacity) > 0 &&
                    name.ToString().StartsWith("Windows Terminal ", StringComparison.Ordinal)) {
                    receiver = window;
                    return false;
                }
            }
            return true;
        }, IntPtr.Zero);
        if (receiver == IntPtr.Zero || GetWindowThreadProcessId(receiver, out uint id) == 0 || id != pid)
            throw new Exception("Own message window unavailable");
        // WM_HOTKEY, binding 0, Ctrl+Alt+Shift+F24.
        if (SendMessageTimeout(receiver, 0x0312, IntPtr.Zero, (IntPtr)((0x87 << 16) | 7),
                               2, 2000, out _) == IntPtr.Zero)
            throw new Exception("Fixture jump not delivered");
    }
    public static Rect Bounds(IntPtr window, uint pid) {
        if (GetWindowThreadProcessId(window, out uint actual) == 0 || actual != pid ||
            !GetWindowRect(window, out Rect rect)) throw new Exception("Test window no longer owned");
        return rect;
    }
}
'@

function Test-OutlineEdge($bitmap, [int]$x, [int]$y, [int]$dx, [int]$dy, [int]$depth) {
    if ($softOutline -or $darkOutline) {
        # At 100% scaling UIA includes four pixels of flare on either side.
        # WinUI shades the top pixel before painting the outer stroke.
        $inset = if ($dx) { 4 } else { 0 }
        $x += $inset * $dx
        $outer = $bitmap.GetPixel($x, $y)
        $inner = $bitmap.GetPixel($x + $dx, $y + $dy)
        $fill = $bitmap.GetPixel($x + 2 * $dx, $y + 2 * $dy)
        $shade = if ($dy -eq 1) { 12 } else { 2 }
        $stroke = @{ R = 11; G = 13; B = 18 }
        foreach ($channel in 'R','G','B') {
            $base = 0.4 * $fill.$channel
            $dark = $base + 0.6 * $stroke[$channel]
            $expectedOuter = if ($darkOutline) { $dark } else { $base + 153 }
            $expectedInner = if ($darkOutline) { $fill.$channel } else { $dark }
            $delta = $expectedOuter - $outer.$channel
            if ($delta -lt -2 -or $delta -gt $shade -or
                [Math]::Abs($expectedInner - $inner.$channel) -gt 2) { return $false }
        }
        return $true
    }
    # Scan from outside in. UI Automation bounds include the native tab flares.
    $previous = -1
    for ($i = 0; $i -lt $depth; $i++) {
        $rgb = $bitmap.GetPixel($x + $dx * $i, $y + $dy * $i).ToArgb() -band 0xffffff
        if ($previous -eq 0xffffff -and $rgb -eq 0x0b0d12) { return $true }
        $previous = $rgb
    }
    return $false
}

function Assert-OutlineTurn($bitmap, [int]$x, [int]$bottom, [int]$inward) {
    # At 100% the native four-pixel flare is inside the UIA bounds.
    # The straight side must give way to the fill. The same stroke must
    # pass through both the diagonal and the outer part of the last row.
    $side = $x + 4 * $inward
    $fill = $bitmap.GetPixel($side + 2 * $inward, $bottom)
    $straight = $bitmap.GetPixel($side, $bottom - 4)
    $last = $bitmap.GetPixel($side, $bottom)
    $bend = $bitmap.GetPixel($side - $inward, $bottom - 1)
    $end = $bitmap.GetPixel($side - 2 * $inward, $bottom)
    foreach ($channel in 'R','G','B') {
        $contrast = $fill.$channel - $straight.$channel
        if ([Math]::Abs($last.$channel - $fill.$channel) -gt 2 -or
            ($contrast -ge 60 -and ($bend.$channel -gt $fill.$channel - 0.3 * $contrast -or
                                    $end.$channel -gt $fill.$channel - 0.3 * $contrast))) {
            throw "Incorrect lower curve at x=$x on $channel. Side $straight, turn $bend, end $end, last $last, fill $fill."
        }
    }
}

function Read-TabStrip([int]$expectedSelection = -1, [bool]$zoomed = $Maximized.IsPresent) {
    $bounds = [TabProbe]::Bounds($handle, $child.Id)
    if ($Maximized -and [TabProbe]::IsZoomed($handle) -ne $zoomed) { throw 'Unexpected window state.' }
    if ($zoomed) { $workTop = [TabProbe]::WorkTop($handle) }
    $width = $bounds.right - $bounds.x
    $height = [int]($tabs[0].Current.BoundingRectangle.Bottom - $bounds.y) + 1
    if ($width -lt 200 -or $width -gt 8192 -or $height -lt 16 -or $height -gt 300) {
        throw 'Unexpected tab strip geometry.'
    }
    if ($Active) {
        $height += [int](2 * $tabs[0].Current.BoundingRectangle.Height)
    }
    $bitmap = [Drawing.Bitmap]::new($width, $height, [Drawing.Imaging.PixelFormat]::Format32bppRgb)
    try {
        $graphics = [Drawing.Graphics]::FromImage($bitmap)
        try {
            $dc = $graphics.GetHdc()
            try {
                if (![TabProbe]::PrintWindow($handle, $dc, 2)) { throw 'PrintWindow failed.' }
            } finally { $graphics.ReleaseHdc($dc) }
        } finally { $graphics.Dispose() }
        if ($Active) {
            # Every printed line has a unique red channel and identical green/blue.
            $marker = $bitmap.GetPixel([int]($width / 5), $height - 1).ToArgb() -band 0xffffff
            if (($marker -band 0xffff) -ne 0x5a2b) { throw 'History line not visible.' }
        }
        $index = 0
        foreach ($tab in $tabs) {
            $r = $tab.Current.BoundingRectangle
            $x = $r.X - $bounds.x
            $y = $r.Y - $bounds.y
            if ($x -lt 0 -or $y -lt 0 -or $x + $r.Width -gt $width -or $y + $r.Height -gt $height) {
                throw "Test tab $index is clipped. Check the fixture size and desktop scaling."
            }
            if ($Outline -and $expectedSelection -ge 0) {
                $depth = [Math]::Ceiling($r.Height / 3)
                $cx = [int]($x + $r.Width / 2)
                $cy = [int]($y + $r.Height / 2)
                # The native header can start above the work area. Never count
                # an off-screen stroke as visible, even if PrintWindow drew it.
                $topY = $y
                if ($zoomed) {
                    $topY += 2
                    $gap = $topY + $bounds.y - $workTop
                    if ($gap -lt 1) { throw "No visible gap above tab $index." }
                }
                $top = Test-OutlineEdge $bitmap $cx $topY 0 1 $depth
                $left = Test-OutlineEdge $bitmap $x $cy 1 0 $depth
                $right = Test-OutlineEdge $bitmap ($x + $r.Width - 1) $cy -1 0 $depth
                $bottom = Test-OutlineEdge $bitmap $cx ($y + $r.Height - 1) 0 -1 $depth
                $selected = $index -eq $expectedSelection
                if ($top -ne $selected -or $left -ne $selected -or $right -ne $selected -or $bottom) {
                    throw "Tab $index selected=$selected outline top=$top left=$left right=$right bottom=$bottom"
                }
                if ($curvedEnds -and $Palette -and $selected) {
                    $lastY = $y + $r.Height - 1
                    Assert-OutlineTurn $bitmap $x $lastY 1
                    Assert-OutlineTurn $bitmap ($x + $r.Width - 1) $lastY -1
                }
            }
            $index++
            $color = $bitmap.GetPixel([int]($x + $r.Width * .71), [int]($y + $r.Height * .35))
            # Compare the ring area on an unchanged, fully lit background.
            $ink = 0
            if ($color.R -eq 255 -and $color.G -eq 179 -and $color.B -eq 0) {
                for ($i = 6; $i -lt 31; $i++) {
                    for ($j = 6; $j -lt 26; $j++) {
                        $ink += 255 - $bitmap.GetPixel([int]($x + $r.Height * $i / 32), [int]($y + $r.Height * $j / 32)).R
                    }
                }
            }
            $green = 0
            if ($Completion -or $Compact) {
                # Count the badge fill separately from the project background.
                for ($i = 4; $i -lt 76; $i += 2) {
                    for ($j = 7; $j -lt 26; $j += 2) {
                        $pixel = $bitmap.GetPixel([int]($x + $r.Height * $i / 32), [int]($y + $r.Height * $j / 32))
                        if (($pixel.ToArgb() -band 0xffffff) -eq 0x107c41) { $green++ }
                    }
                }
            }
            $sample = [ordered]@{ rgb = $color.ToArgb() -band 0xffffff; ink = $ink; badge = ($green -ge 8) }
            if ($Edge) {
                # Sample the bed above the glyph, inside the outline.
                $bed = $bitmap.GetPixel([int]($x + $r.Height * .65), [int]($y + $r.Height * .19))
                $sample.red = [int]$bed.R
                $sample.green = [int]$bed.G
                $sample.blue = [int]$bed.B
            }
            if ($Compact) {
                # Measure the two outer tips separately. A static cyan dot must fail.
                $left = 32
                $right = -1
                $cyan = 0
                for ($i = 1; $i -lt 31; $i++) {
                    for ($j = -6; $j -le 6; $j++) {
                        $px = $bitmap.GetPixel([int]$x + $i, [int]($y + $r.Height / 2) + $j)
                        if ($px.B -ge 210 -and $px.G -ge 180 -and $px.R -le 156 -and $px.G -gt $px.R + 55) {
                            $cyan++
                            $left = [Math]::Min($i, $left)
                            $right = [Math]::Max($i, $right)
                        }
                    }
                }
                $sample.fold = $cyan -ge 10 -and $left -lt 14 -and $right -gt 17
                $sample.left = $left
                $sample.right = $right
            }
            if ($Active -and $index -eq 4) { $sample.historyLine = $marker -shr 16 }
            [pscustomobject]$sample
        }
    } finally { $bitmap.Dispose() }
}

function Assert-TabPhase($index, $begin, $end, $phase, $mode, $accent = 0xffb300) {
    $samples = @($rows | Where-Object { $_.ms -ge $begin -and $_.ms -lt $end } | ForEach-Object { $_.strip[$index] })
    if ($samples.Count -lt 5) { throw "Insufficient samples for tab $index during $phase" }
    if ($Edge) {
        $changed = @($samples | Where-Object { $_.rgb -ne $baseline[$index].rgb }).Count
        $levels = @($samples.red | Sort-Object -Unique)
        $low = $levels[0]
        $high = $levels[-1]
        $peak = @($samples | Where-Object { $_.red -ge 225 -and
            $(if ($accent -eq 0xffb300) { $_.green -ge 145 -and $_.blue -le 15 }
              else { $_.green -le 75 -and $_.blue -le 65 }) }).Count
        $summary = "tab $index $phase projectChanges=$changed edge=$low..$high levels=$($levels.Count) peak=$peak/$($samples.Count)"
        Write-Output $summary
        $ok = switch ($mode) {
            'clear' {
                $base = $baseline[$index]
                @($samples | Where-Object {
                    $_.red -ne $base.red -or $_.green -ne $base.green -or $_.blue -ne $base.blue
                }).Count -eq 0
            }
            'steady' { $peak -eq $samples.Count }
            default { $low -lt 85 -and $high -gt 220 -and $levels.Count -ge 7 -and $peak -ge 2 }
        }
        if ($changed) {
            $first = $rows | Where-Object {
                $_.ms -ge $begin -and $_.ms -lt $end -and $_.strip[$index].rgb -ne $baseline[$index].rgb
            } | Select-Object -First 1
            throw ('{0} ms, foreground={1}, fill #{2:X6} changed to #{3:X6} for {4}' -f
                $first.ms,$first.foreground,$baseline[$index].rgb,$first.strip[$index].rgb,$summary)
        }
        if (!$ok) { throw "Expected $mode for $summary" }
        return
    }
    $edges = 0
    $lit = 0
    $previous = $null
    foreach ($s in $samples) {
        $bright = $s.rgb -eq $accent
        if ($bright) { $lit++ }
        if ($null -ne $previous -and $previous -ne $bright) { $edges++ }
        $previous = $bright
    }
    $ink = @($samples.ink | Sort-Object -Unique)
    $restored = @($samples | Where-Object { $_.rgb -eq $baseline[$index].rgb }).Count
    $ok = switch ($mode) {
        'blink' { $edges -ge 3 -and $lit -ge 3 -and $restored -ge 3 }
        'pulse' {
            # The pinned orange header should alternate with its dark shade.
            $dark = @($samples | Where-Object { $_.rgb -eq 0x532607 }).Count
            $edges -ge 3 -and $lit -ge 3 -and $dark -ge 3 -and $dark + $lit -eq $samples.Count
        }
        'steady' { $lit -eq $samples.Count -and $ink.Count -ge 3 }
        'clear' { $restored -eq $samples.Count }
    }
    $summary = "tab $index $phase edges=$edges lit=$lit/$($samples.Count) base=$restored ringLevels=$($ink.Count)"
    Write-Output $summary
    if (!$ok) {
        $base = '{0:x6}' -f $baseline[$index].rgb
        $colors = ($samples | Group-Object rgb | ForEach-Object { '{0:x6}={1}' -f [int]$_.Name, $_.Count }) -join ','
        throw "Expected $mode for $summary (original=$base measured=$colors)"
    }
}

function Assert-Compact($index, $begin, $end, $visible, $reason) {
    $samples = @($rows | Where-Object { $_.ms -ge $begin -and $_.ms -lt $end } | ForEach-Object { $_.strip[$index] })
    $count = @($samples | Where-Object fold).Count
    $widths = @($samples | ForEach-Object { $_.right - $_.left } | Sort-Object -Unique)
    $delta = $widths[-1] - $widths[0]
    Write-Output "tab $index $reason arrows=$count/$($samples.Count) span=$($widths -join ',')"
    if ($samples.Count -lt 5 -or $count -ne ([int]$visible * $samples.Count) -or
        ($visible -and ($delta -lt 3 -or @($samples.left | Sort-Object -Unique).Count -lt 2 -or
                        @($samples.right | Sort-Object -Unique).Count -lt 2))) {
        throw "Unexpected compact signal or motion for $reason"
    }
}

function Assert-Badge($index, $begin, $end, $visible, $reason) {
    $samples = @($rows | Where-Object { $_.ms -ge $begin -and $_.ms -lt $end } | ForEach-Object { $_.strip[$index] })
    $count = @($samples | Where-Object badge).Count
    Write-Output "tab $index $reason badge=$count/$($samples.Count)"
    if ($samples.Count -lt 3 -or $count -ne ([int]$visible * $samples.Count)) {
        throw "Unexpected completion badge for $reason"
    }
}

function Assert-ProjectTitles([string]$reason, [string[]]$expected, [string]$windowTitle) {
    $limit = [datetime]::UtcNow.AddSeconds(6)
    do {
        Start-Sleep -Milliseconds 100
        $null = [TabProbe]::Bounds($handle, $child.Id)
        $child.Refresh()
        $names = @($form.FindAll([Windows.Automation.TreeScope]::Descendants, $query) |
            ForEach-Object { $_.Current.Name })
        if (($names -join '|') -ceq ($expected -join '|') -and $child.MainWindowTitle.Contains($windowTitle)) {
            Write-Output "PASS $reason [$($names -join ', ')]"
            return
        }
    } until ([datetime]::UtcNow -gt $limit)
    throw "Failed $reason [$($names -join ', ')] window title [$($child.MainWindowTitle)]"
}

$root = Join-Path ([IO.Path]::GetTempPath()) ('lf-tab-probe-' + [guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $root
$child = $null
$dpi = [TabProbe]::SetThreadDpiAwarenessContext([IntPtr](-4))
try {
    foreach ($item in $items) {
        $path = Join-Path $root $item.path
        $null = [IO.Directory]::CreateDirectory((Split-Path $path))
        [IO.File]::Copy((Join-Path $runtime $item.path), $path, $false)
        if ((Get-FileHash -LiteralPath $path).Hash -ine $item.sha256) { throw 'Copy mismatch.' }
    }
    $null = New-Item -ItemType Directory -Path (Join-Path $root 'settings')
    $guid = '{' + [guid]::NewGuid().ToString() + '}'
    $settings = @{
        defaultProfile = $guid
        firstWindowPreference = 'defaultProfile'
        windowingBehavior = 'useNew'
        # A background tab is translucent. Keep the surface under it constant
        # even when another application takes focus during the sample.
        theme = 'LF probe'
        themes = @(@{
            name = 'LF probe'
            window = @{ applicationTheme = 'dark' }
            tab = @{ background = 'terminalBackground'; unfocusedBackground = '#00000000' }
            tabRow = @{ background = '#2E2E2E'; unfocusedBackground = '#2E2E2E' }
        })
        useAcrylicInTabRow = $false
        disableAnimations = $true
        profiles = @{ list = @(@{
            name = 'LF isolated test'
            guid = $guid
            commandline = 'cmd.exe /d'
            bellStyle = 'none'
            closeOnExit = 'always'
        }) }
    }
    if ($ProjectTitles) {
        $settings.actions = @(
            @{id='User.SetLabel'; command=@{action='renameTab'; title='Chosen'}},
            @{id='User.ClearLabel'; command=@{action='renameTab'; title=''}}
        )
        $settings.keybindings = @(@{id='User.SetLabel';keys='f7'},@{id='User.ClearLabel';keys='f8'})
    }
    if ($Palette) { $settings.themes[0].window.applicationTheme = $Palette }
    if ($Maximized) { $settings.launchMode = 'maximized' }
    if ($Jump) {
        $settings.actions = @(@{ id='User.ShowWaitingPane'; command=@{
            action='globalSummon'; desktop='any'; monitor='any'; toggleVisibility=$false; waitingPane=$true
        } })
        $settings.keybindings = @(@{id='User.ShowWaitingPane'; keys='ctrl+alt+shift+f24'})
        [IO.File]::WriteAllText("$root\jump", 'on')
    }
    $settings | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath "$root\settings\settings.json"
    if ($Compact) { [IO.File]::WriteAllText("$root\compact", 'on') }
    if ($Completion) { [IO.File]::WriteAllText("$root\completion", 'on') }
    if ($Edge) { [IO.File]::WriteAllText("$root\edge", 'on') }
    if ($Active) { [IO.File]::WriteAllText("$root\active", 'on') }
    # Synthetic equivalent of the watcher's quarter-ring protocol. The sender
    # resumes the pulse early so the acceptance test needs no two-minute pause.
    Set-Content -LiteralPath "$root\send.ps1" -Value @'
param($Role)
$ErrorActionPreference = 'Stop'
if ($Role -in 'First','Locked','Fallback','Left','Right') {
    $folder = switch ($Role) {
        'Fallback' { '/home/test' }
        'Left' { '/home/test/Projects/atlas-desk' }
        default { '/home/test/Projects/atlas-site/src' }
    }
    [Console]::Write(('{0}]9;9;{1}{0}\{0}]2;Task {2}{0}\' -f [char]27, $folder, $Role))
    [IO.File]::WriteAllText("$PSScriptRoot\$Role.ready", 'ready')
    $limit = [datetime]::UtcNow.AddSeconds(55)
    $step = 0
    while (![IO.File]::Exists("$PSScriptRoot\stop") -and [datetime]::UtcNow -lt $limit) {
        if ($Role -eq 'Right') {
            if ($step -eq 0 -and [IO.File]::Exists("$PSScriptRoot\title")) {
                [Console]::Write(('{0}]2;Revised task{0}\' -f [char]27))
                $step++
            }
            if ($step -eq 1 -and [IO.File]::Exists("$PSScriptRoot\change")) {
                [Console]::Write(('{0}]9;9;/home/test/Projects/tools/lib{0}\' -f [char]27))
                $step++
            }
            if ($step -eq 2 -and [IO.File]::Exists("$PSScriptRoot\folder")) {
                [Console]::Write(('{0}]9;9;/home/test/Projects/other/lib{0}\' -f [char]27))
                [IO.File]::WriteAllText("$PSScriptRoot\sent", 'sent')
                $step++
            }
        }
        Start-Sleep -Milliseconds 70
    }
    exit
}
$blue = '#3366CC'
$amber = '#FFB300'
$end = [string][char]27 + '\'
function Send-Frame($color, $state, $value) {
    [Console]::Write(("{0}]4;264;{1}{2}{0}]9;4;{3};{4}{2}" -f [char]27, $color, $end, $state, $value))
}
if ($Role -eq 'Active') {
    foreach ($line in 10..185) {
        [Console]::WriteLine(("{0}[48;2;{1};90;43m{2}{0}[0m" -f [char]27, $line, (' ' * 56)))
    }
}
$jump = [IO.File]::Exists("$PSScriptRoot\jump")
if ($jump -and $Role -eq 'Split') { $blue = '#078177' }
Send-Frame $blue 0 0
[IO.File]::WriteAllText("$PSScriptRoot\$Role.ready", 'ready')
$limit = [datetime]::UtcNow.AddSeconds(25)
while (![IO.File]::Exists("$PSScriptRoot\start")) {
    # A failed startup assertion still needs a clean exit so Terminal will
    # close the synthetic tabs instead of keeping a failed shell open.
    if ([IO.File]::Exists("$PSScriptRoot\stop")) { exit 0 }
    if ([datetime]::UtcNow -gt $limit) { exit 1 }
    Start-Sleep -Milliseconds 50
}
$epoch = [long][IO.File]::ReadAllText("$PSScriptRoot\start")
$completion = [IO.File]::Exists("$PSScriptRoot\completion")
$edge = [IO.File]::Exists("$PSScriptRoot\edge")
$active = [IO.File]::Exists("$PSScriptRoot\active")
$done = "{0}]9001;LF;Done{1}" -f [char]27, $end
$compact = [IO.File]::Exists("$PSScriptRoot\compact")
$steps = if ($compact) { 68 } else { 40 }
for ($i = 0; $i -le $steps; $i++) {
    $delay = $epoch + 600 * $i - [datetimeoffset]::UtcNow.ToUnixTimeMilliseconds()
    if ($delay -gt 0) { Start-Sleep -Milliseconds $delay }
    if ([IO.File]::Exists("$PSScriptRoot\stop")) { break }
    if ($compact) {
        $prefix = "{0}]9001;LF;ClaudeCompact;" -f [char]27
        if ($Role -eq 'Regular' -and !$i) {
            [Console]::Write($prefix + "1;extra$end" + ("{0}]9001;LF;CodexCompact;1{1}" -f [char]27, $end))
        }
        # The first tab loses its end. The split's inactive pane owns the lease.
        if ($Role -ne 'Partner' -and $i -eq 3) { [Console]::Write($prefix + "1$end") }
        if ($i -eq 13 -and $Role -in 'Regular','Idle') { [Console]::Write($prefix + "0$end") }
        if ($Role -eq 'Partner') {
            if ($i -eq 8) { Send-Frame $blue 4 25 }
            if ($i -eq 14) { Send-Frame $blue 2 50 }
            if ($i -eq 20) { Send-Frame $blue 1 50 }
            if ($i -eq 25) { Send-Frame $blue 0 0 }
            if ($i -eq 26) { [Console]::Write($done) }
        }
        if ($Role -eq 'Split' -and $i -eq 17) { [Console]::Write($prefix + "1$end") }
        if ($Role -eq 'Split' -and $i -eq 31) { [Console]::Write($prefix + "0$end") }
        continue
    }
    if ($jump) {
        # The unpinned split is inactive. Keep the legacy marker steady
        # through the jump, then alternate it with the pane's project color.
        if ($Role -eq 'Split' -and $i -ge 2) {
            if ($i -lt 14) {
                $color = if ($i -lt 8 -or $i % 2 -eq 0) { $amber } else { $blue }
                Send-Frame $color 4 ((1 + $i % 4) * 25)
            } elseif ($i -eq 14) { Send-Frame $blue 0 0 }
        }
        continue
    }
    if ($active) {
        if ($Role -ne 'Active' -or $i -lt 2) { continue }
        # A recently visited orange project gets a steady red legacy marker.
        # State 4 still means a question. State 2 is an actual error.
        if ($i -lt 10) { Send-Frame '#FF3B30' 4 ((1 + $i % 4) * 25) }
        if ($i -in 10,20) { Send-Frame '#F97316' 0 0 }
        if ($i -eq 13) { Send-Frame '#F97316' 2 50 }
        if ($i -eq 23) { Send-Frame '#F97316' 1 50 }
        continue
    }
    if ($completion) {
        if ($Role -eq 'Pinned' -and $i -in 2,12) { [Console]::Write($done) }
        if ($Role -eq 'Regular') {
            if ($i -eq 2) { Send-Frame $blue 1 100 }
            if ($i -eq 4) { Send-Frame $blue 0 0 }
            if ($i -eq 6) { [Console]::Write(("{0}]9001;LF;Done;extra{1}" -f [char]27, $end)) }
        }
        if (!$edge) {
            if ($Role -eq 'Split' -and $i -in 2,9,16) { [Console]::Write($done) }
            if ($Role -eq 'Partner') {
                if ($i -eq 7) { Send-Frame $amber 4 25 }
                if ($i -eq 14) { Send-Frame $blue 0 0 }
                if ($i -eq 18) { Send-Frame $blue 2 50 }
            }
        } elseif ($Role -eq 'Split') {
            if ($i -in 2,9,20) { [Console]::Write($done) }
            if ($i -eq 24) { Send-Frame $blue 1 50 }
            if ($i -eq 26) { Send-Frame $blue 0 0 }
        } elseif ($Role -eq 'Partner') {
            if ($i -eq 7) { Send-Frame $amber 4 25 }
            if ($i -eq 11) { Send-Frame $blue 1 50 }
            if ($i -in 14,21) { Send-Frame $blue 0 0 }
            if ($i -eq 18) { Send-Frame $blue 2 50 }
        }
        continue
    }
    if ($Role -in 'Idle','Partner' -or $i -lt 2) { continue }
    if ($edge -and $Role -eq 'Regular' -and $i -eq 2) { continue }
    if ($i -ge 29 -and $i -lt 32 -or $i -ge 39) { Send-Frame $blue 0 0; continue }
    if ($Role -eq 'Split' -and $i -ge 32) { Send-Frame $blue 2 50; continue }
    $visit = if ($Role -eq 'Pinned') { 10 } elseif ($Role -eq 'Regular') { 12 } else { 20 }
    $color = if ($i % 2 -eq 0 -or ($i -ge $visit -and $i -lt 20)) { $amber } else { $blue }
    Send-Frame $color 4 ((1 + $i % 4) * 25)
}
'@
    $exe = Join-Path $root 'WindowsTerminal.exe'
    $roles = 'Pinned','Regular','Split','Partner','Idle'
    if ($Active) { $roles[4] = 'Active' }
    if ($ProjectTitles) { $roles = 'First','Locked','Fallback','Left','Right' }
    if ($Palette) {
        $colors = [ordered]@{ Pinned = '0D9488'; Regular = '25262A'; Pale = 'E8F1FB'; Idle = 'FFCA45' }
        $roles = @($colors.Keys)
    }
    $commands = foreach ($role in $roles) {
        $verb = switch ($role) {
            'Pinned' { 'new-tab --tabColor "#3366CC"' }
            'Active' { 'new-tab --tabColor "#F97316"' }
            'Idle' { if ($Outline) { 'new-tab --tabColor "#FFCA45"' } else { 'new-tab' } }
            { $_ -in 'Partner','Right' } { 'split-pane -V' }
            default { 'new-tab' }
        }
        if ($Palette) { $verb = 'new-tab --tabColor "#{0}"' -f $colors[$role] }
        $title = if ($ProjectTitles -and $role -ne 'Locked') { '--useApplicationTitle' } else { "--title LF-$role --suppressApplicationTitle" }
        '{0} {1} "{2}\pwsh.exe" -NoLogo -NoProfile -NonInteractive -File "{3}\send.ps1" {4}' -f $verb, $title, $PSHOME, $root, $role
    }
    $target = if ($Completion) { 'LF-Completion' } else { 'new' }
    if ($ProjectTitles) { $target = 'LF-' + [guid]::NewGuid().ToString('N') }
    $size = if ($Maximized) { '--maximized' } else { '--size 110,12' }
    $arguments = "-w $target $size " + ($commands -join ' ; ')
    $child = Start-Process -FilePath $exe -WorkingDirectory $root -ArgumentList $arguments -PassThru
    $limit = [datetime]::UtcNow.AddSeconds(20)
    do {
        Start-Sleep -Milliseconds 130
        $child.Refresh()
        if ($child.HasExited -or $child.Path -ine $exe) { throw 'Fixture unavailable.' }
        if ([datetime]::UtcNow -gt $limit) { throw 'Timeout waiting for recipients.' }
    } until ($child.MainWindowHandle -ne [IntPtr]::Zero -and
             @($roles | Where-Object { !(Test-Path -LiteralPath "$root\$_.ready") }).Count -eq 0)
    $handle = $child.MainWindowHandle
    $null = [TabProbe]::Bounds($handle, $child.Id)
    $form = [Windows.Automation.AutomationElement]::FromHandle($handle)
    $query = [Windows.Automation.PropertyCondition]::new(
        [Windows.Automation.AutomationElement]::ControlTypeProperty, [Windows.Automation.ControlType]::TabItem)
    $tabs = $form.FindAll([Windows.Automation.TreeScope]::Descendants, $query)
    $pattern = [Windows.Automation.SelectionItemPattern]::Pattern
    if ($tabs.Count -ne 4 -or !$tabs[3].GetCurrentPattern($pattern).Current.IsSelected) {
        throw 'Expected four tabs with the last one selected.'
    }
    Start-Sleep -Milliseconds 400
    if ($ProjectTitles) {
        $expected = 'atlas-site','LF-Locked','Task Fallback','atlas-site · 2'
        Assert-ProjectTitles 'directory, locked title, fallback and duplicate' $expected 'Task Right'
        [IO.File]::WriteAllText("$root\title", 'go')
        Assert-ProjectTitles 'title changed, label stable' $expected 'Revised task'
        [IO.File]::WriteAllText("$root\change", 'go')
        $expected[3] = 'tools'
        Assert-ProjectTitles 'directory changed, title stable' $expected 'Revised task'
        [TabProbe]::Rename($handle, $child.Id, 0x76, 0x41) # F7
        $expected[3] = 'Chosen'
        Assert-ProjectTitles 'manual override' $expected 'Chosen'
        [IO.File]::WriteAllText("$root\folder", 'go')
        $limit = [datetime]::UtcNow.AddSeconds(4)
        while (![IO.File]::Exists("$root\sent")) {
            if ([datetime]::UtcNow -gt $limit) { throw 'Directory update not sent.' }
            Start-Sleep -Milliseconds 70
        }
        Start-Sleep -Milliseconds 300
        Assert-ProjectTitles 'manual name survives directory change' $expected 'Chosen'
        [TabProbe]::Rename($handle, $child.Id, 0x77, 0x42) # F8
        $expected[3] = 'other'
        Assert-ProjectTitles 'reset follows the current directory' $expected 'Revised task'
        foreach ($side in 'left','right') {
            $null = [TabProbe]::Bounds($handle, $child.Id)
            $client = Start-Process -FilePath $exe -WorkingDirectory $root -ArgumentList "-w $target move-focus $side" -PassThru
            if (!$client.WaitForExit(5000) -or $client.ExitCode) { throw 'Could not change pane focus.' }
            $expected[3] = if ($side -eq 'left') { 'atlas-desk' } else { 'other' }
            $task = if ($side -eq 'left') { 'Task Left' } else { 'Revised task' }
            Assert-ProjectTitles "focus $side" $expected $task
        }
        return
    }
    if ($Palette) {
        if ($Maximized) {
            # Check the initial selection before any tab change can repair it.
            $null = @(Read-TabStrip 3)
            Write-Output "PASS $Palette started maximized"
        }
        # Move off the initial tab first. Selecting it twice can superimpose
        # the keyboard focus rectangle over the outline under test.
        foreach ($index in 0..3) {
            $null = [TabProbe]::Bounds($handle, $child.Id)
            $selection = $tabs[$index].GetCurrentPattern($pattern)
            $selection.Select()
            Start-Sleep -Milliseconds 240
            if (!$selection.Current.IsSelected) { throw 'Palette selection failed.' }
            $strip = @(Read-TabStrip $index)
            $expected = $colors[$index]
            if ($strip[$index].rgb -ne [Convert]::ToInt32($expected, 16)) {
                throw ('Expected #{0} fill, got #{1:X6}' -f $expected,$strip[$index].rgb)
            }
            if ($darkOutline) {
                # A 77/255 project fill over the #2E2E2E fixture row, then 20% black.
                for ($i = 0; $i -lt $colors.Count; $i++) {
                    if ($i -eq $index) { continue }
                    $raw = [Convert]::ToInt32($colors[$i], 16)
                    foreach ($shift in 16, 8, 0) {
                        $channel = ($raw -shr $shift) -band 255
                        $target = [Math]::Round(0.8 * (77 * $channel + 178 * 46) / 255)
                        $actual = ($strip[$i].rgb -shr $shift) -band 255
                        if ([Math]::Abs($actual - $target) -gt 2) {
                            throw ('Tab {0} #{1:X6} inactive fill #{2:X6}, channel {3} expected {4}' -f
                                $i,$raw,$strip[$i].rgb,$shift,$target)
                        }
                    }
                }
                Write-Output "PASS $Palette inactive fills with #$expected selected"
            }
            Write-Output "PASS $Palette selected outline on #$expected"
        }
        if ($Maximized) {
            $window = $form.GetCurrentPattern([Windows.Automation.WindowPattern]::Pattern)
            foreach ($state in 'Normal','Maximized','Normal') {
                $null = [TabProbe]::Bounds($handle, $child.Id)
                $window.SetWindowVisualState([Windows.Automation.WindowVisualState]$state)
                Start-Sleep -Milliseconds 500
                $null = @(Read-TabStrip 3 ($state -eq 'Maximized'))
                Write-Output "PASS $Palette switched to $state with the same tab selected"
            }
        }
        return
    }
    $baseline = @(Read-TabStrip 3)
    if ($Active) {
        [TabProbe]::ScrollHistory($handle, $child.Id)
        Start-Sleep -Milliseconds 450
        $historyLine = @(Read-TabStrip 3)[3].historyLine
        if ($historyLine -ge $baseline[3].historyLine) { throw 'Test window did not scroll up.' }
    }
    $epoch = [datetimeoffset]::UtcNow.ToUnixTimeMilliseconds() + 300
    [IO.File]::WriteAllText("$root\go", "$epoch")
    [IO.File]::Move("$root\go", "$root\start")
    $phase = 0
    $duration = if ($Compact) { 39800 } elseif ($Jump) { 10100 } elseif ($Active) { 15500 } elseif ($Completion -and $Edge) { 17500 } elseif ($Completion) { 12500 } else { 23000 }
    $visits = if ($Compact) { 0 } elseif ($Jump) { 1 } elseif ($Active) { 0 } elseif ($Completion) { 1 } else { 3 }
    $rows = while ($true) {
        $ms = [datetimeoffset]::UtcNow.ToUnixTimeMilliseconds() - $epoch
        if ($ms -gt $duration) { break }
        if ($child.HasExited) { throw 'Unexpected early exit.' }
        if ($Compact -and !$tabs[3].GetCurrentPattern($pattern).Current.IsSelected) { throw 'Compact stole selection.' }
        $verifyIndex = if ($Active) { 3 } else { -1 }
        if ($Jump -and $phase -eq 0 -and $ms -ge 2600) {
            if ($child.Path -ine $exe) { throw 'Unexpected recipient.' }
            $null = [TabProbe]::Bounds($handle, $child.Id)
            [TabProbe]::Jump($child.Id)
            $phase++
        }
        if ($Jump -and $ms -ge 3300) {
            if (!$tabs[2].GetCurrentPattern($pattern).Current.IsSelected) { throw 'Jump missed the split tab.' }
            $verifyIndex = 2
        }
        if (!$Jump -and $phase -lt $visits -and $ms -ge (6000 + $phase * 1200)) {
            $null = [TabProbe]::Bounds($handle, $child.Id)
            $verifyIndex = @(0, 1, 3)[$phase]
            $selection = $tabs[$verifyIndex].GetCurrentPattern($pattern)
            if ($Completion) {
                # UIA selection alone can leave a background pane unfocused.
                # Visit the fixture through its own named window instead.
                $visit = Start-Process -FilePath $exe -WorkingDirectory $root -PassThru `
                    -ArgumentList "-w $target focus-tab -t $verifyIndex"
                if (!$visit.WaitForExit(6000) -or $visit.ExitCode -ne 0) { throw 'Fixture visit failed.' }
            } else {
                $selection.Select()
            }
            Start-Sleep -Milliseconds 85
            if (!$selection.Current.IsSelected) { throw 'Tab selection failed.' }
            $phase++
        }
        [pscustomobject]@{ ms = $ms; foreground = ([TabProbe]::GetForegroundWindow() -eq $handle); strip = @(Read-TabStrip $verifyIndex) }
        Start-Sleep -Milliseconds 115
    }
    if ($Outline) {
        if ($phase -ne $visits) { throw 'Missing selection changes.' }
        Write-Output "PASS selected tab outline (selection changes=$phase)"
    }
    if ($Compact) {
        foreach ($index in 0..3) {
            if (@($rows | Where-Object { $_.strip[$index].rgb -ne $baseline[$index].rgb }).Count) {
                throw "Compact changed project color on tab $index"
            }
            Assert-Compact $index 250 1550 $false baseline
            Assert-Compact $index 2350 4500 $true first
        }
        Assert-Compact 0 32100 36300 $true before-expiry
        Assert-Compact 0 37500 39700 $false expired
        foreach ($index in 1,3) { Assert-Compact $index 8450 11000 $false ended }
        Assert-Compact 2 5500 11500 $false waiting
        Assert-TabPhase 2 5400 8200 question blink
        Assert-TabPhase 2 9000 11700 error blink 0xff3b30
        Assert-Compact 2 12600 14800 $true over-work
        Assert-Compact 2 16100 18400 $true over-completion
        Assert-Badge 2 16100 18400 $false deferred
        Assert-Badge 2 19400 21800 $true restored
        Assert-Compact 2 19400 21800 $false ended
        Write-Output 'PASS Windows Claude compaction, motion, priority, split, selection and expiry'
        return
    }
    if ($Jump) {
        foreach ($part in @(@(3300,5100,'steady'), @(5600,8100,'alternating'), @(9100,10000,'cleared'))) {
            $samples = @($rows | Where-Object { $_.ms -ge $part[0] -and $_.ms -lt $part[1] })
            $correct = @($samples | Where-Object { $_.strip[2].rgb -eq 0x078177 })
            Write-Output "Jump $($part[2]) project color $($correct.Count)/$($samples.Count)"
            if ($samples.Count -lt 4 -or $correct.Count -ne $samples.Count) {
                $bad = $samples | Where-Object { $_.strip[2].rgb -ne 0x078177 } | Select-Object -First 1
                if ($bad) { throw ('Jump changed the project color to {0:x6}' -f $bad.strip[2].rgb) }
                throw 'Insufficient jump samples.'
            }
        }
        Write-Output 'PASS jump to an unpinned sibling retains its own project color'
        return
    }
    if ($Active) {
        foreach ($row in $rows) {
            if ($row.strip[3].historyLine -ne $historyLine) { throw "History moved at $($row.ms) ms." }
        }
        Write-Output "PASS history stayed at line $historyLine for $($rows.Count) samples"
        Assert-TabPhase 3 1750 5850 selected-question pulse
        Assert-TabPhase 3 6550 7680 answered clear
        Assert-TabPhase 3 8350 11800 selected-error pulse 0xff3b30
        Assert-TabPhase 3 12550 13700 recovered clear
        Assert-TabPhase 3 14350 15400 ordinary-progress clear
        foreach ($index in 0,1,2) { Assert-TabPhase $index 150 15400 unaffected clear }
        Write-Output 'PASS selected tab pulses until the request or error clears'
        return
    }
    if ($Completion) {
        $delivery = @($rows | Where-Object { $_.ms -ge 6700 -and $_.ms -le 10400 })
        $inFront = @($delivery | Where-Object foreground).Count
        Write-Output "Completion in foreground $inFront/$($delivery.Count)"
        if ($delivery.Count -lt 3 -or $inFront -ne $delivery.Count) {
            throw 'Test window lost foreground during completion. Expiry requires a focused pane.'
        }
        Assert-Badge 0 100 1100 $false baseline
        Assert-Badge 0 1700 5900 $true background
        Assert-TabPhase 0 1700 5900 pinned-color clear
        Assert-Badge 0 6350 7150 $false visited
        Assert-Badge 0 7700 9900 $true selected
        Assert-Badge 0 10800 12400 $false expired
        Assert-Badge 1 200 12400 $false ordinary-progress-and-malformed
        Assert-Badge 2 1700 4100 $true inactive-pane
        if ($Edge) {
            Assert-Badge 2 4800 6400 $false question-priority
            Assert-Badge 2 7100 8200 $false sibling-working
            Assert-Badge 2 9000 10700 $true deferred-completion
            Assert-Badge 2 13200 14300 $true sibling-quiet
            Assert-Badge 2 16200 17400 $false own-new-work-clears-completion
        } else {
            Assert-Badge 2 4800 9500 $false question-priority
            Assert-Badge 2 9950 10700 $true next-completion
        }
        Assert-Badge 2 11400 12400 $false error-priority
        Assert-Badge 3 100 12400 $false idle
        Write-Output 'PASS Windows tab completion and priority'
        return
    }
    if ($Edge) {
        # The second sender starts 600 ms later. A clock per tab will disagree.
        $overlap = @($rows | Where-Object { $_.ms -ge 2400 -and $_.ms -lt 5750 })
        $aligned = @($overlap | Where-Object {
            [Math]::Abs($_.strip[0].red - $_.strip[1].red) -le 8
        })
        if ($overlap.Count -lt 12 -or $aligned.Count -lt .9 * $overlap.Count) { throw 'Independent edge phases.' }
        Write-Output "PASS synchronized edges $($aligned.Count)/$($overlap.Count)"
    }
    foreach ($index in 0,1,2) {
        $start = if ($Edge -and $index -eq 1) { 2350 } else { 1650 }
        Assert-TabPhase $index $start 5800 first blink
        if ($index -lt 2) { Assert-TabPhase $index 8900 11900 visited steady }
        Assert-TabPhase $index 13300 17200 reminder blink
        Assert-TabPhase $index 17800 19100 cleared clear
        if ($index -eq 2) { Assert-TabPhase $index 19600 22900 error blink 0xff3b30 }
        else { Assert-TabPhase $index 19600 22900 new blink }
    }
    Assert-TabPhase 3 1600 5800 idle clear
    Assert-TabPhase 3 8900 22900 idle clear
} finally {
    $null = [TabProbe]::SetThreadDpiAwarenessContext($dpi)
    [IO.File]::WriteAllText("$root\stop", 'stop')
    if ($child -and !$child.WaitForExit(9000)) { throw "Window still running. Preserved $root" }
    Remove-Item -LiteralPath $root -Recurse -Force
}
Write-Output 'PASS Windows tab attention, animation, reminders and reset'
