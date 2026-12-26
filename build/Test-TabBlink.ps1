#Requires -Version 7.4
# Exercise a verified portable candidate on an interactive Windows desktop.
# Only this script's new process is sampled. -Active scrolls its own window.
# No global input, clipboard use or saved screenshots.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$PackageDirectory,
    [Parameter(Mandatory)][ValidatePattern('^[0-9a-f]{64}$')][string]$ReceiptSha256,
    [switch]$Run,
    [switch]$Completion,
    [switch]$Outline,
    [switch]$Active
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ($Active -and $Completion) { throw 'Run -Active and -Completion separately.' }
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
    [StructLayout(LayoutKind.Sequential)] public struct Rect { public int x, y, right, bottom; }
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
    public static Rect Bounds(IntPtr window, uint pid) {
        if (GetWindowThreadProcessId(window, out uint actual) == 0 || actual != pid ||
            !GetWindowRect(window, out Rect rect)) throw new Exception("Test window no longer owned");
        return rect;
    }
}
'@

function Test-DoubleEdge($bitmap, [int]$x, [int]$y, [int]$dx, [int]$dy, [int]$depth) {
    # Scan from outside in. UI Automation bounds include the native tab flares.
    $previous = -1
    for ($i = 0; $i -lt $depth; $i++) {
        $rgb = $bitmap.GetPixel($x + $dx * $i, $y + $dy * $i).ToArgb() -band 0xffffff
        if ($previous -eq 0xffffff -and $rgb -eq 0x0b0d12) { return $true }
        $previous = $rgb
    }
    return $false
}

function Read-TabStrip([int]$expectedSelection = -1) {
    $bounds = [TabProbe]::Bounds($handle, $child.Id)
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
            if ($Outline -and $expectedSelection -ge 0) {
                $depth = [Math]::Ceiling($r.Height / 3)
                $cx = [int]($x + $r.Width / 2)
                $cy = [int]($y + $r.Height / 2)
                $top = Test-DoubleEdge $bitmap $cx $y 0 1 $depth
                $left = Test-DoubleEdge $bitmap $x $cy 1 0 $depth
                $right = Test-DoubleEdge $bitmap ($x + $r.Width - 1) $cy -1 0 $depth
                $bottom = Test-DoubleEdge $bitmap $cx ($y + $r.Height - 1) 0 -1 $depth
                $selected = $index -eq $expectedSelection
                if ($top -ne $selected -or $left -ne $selected -or $right -ne $selected -or $bottom) {
                    throw "Tab $index selected=$selected outline top=$top left=$left right=$right bottom=$bottom"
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
            if ($Completion) {
                # Count the badge fill separately from the project background.
                for ($i = 4; $i -lt 76; $i += 2) {
                    for ($j = 7; $j -lt 26; $j += 2) {
                        $pixel = $bitmap.GetPixel([int]($x + $r.Height * $i / 32), [int]($y + $r.Height * $j / 32))
                        if (($pixel.ToArgb() -band 0xffffff) -eq 0x107c41) { $green++ }
                    }
                }
            }
            $sample = [ordered]@{ rgb = $color.ToArgb() -band 0xffffff; ink = $ink; badge = ($green -ge 8) }
            if ($Active -and $index -eq 4) { $sample.historyLine = $marker -shr 16 }
            [pscustomobject]$sample
        }
    } finally { $bitmap.Dispose() }
}

function Assert-TabPhase($index, $begin, $end, $phase, $mode, $accent = 0xffb300) {
    $samples = @($rows | Where-Object { $_.ms -ge $begin -and $_.ms -lt $end } | ForEach-Object { $_.strip[$index] })
    if ($samples.Count -lt 5) { throw "Insufficient samples for tab $index during $phase" }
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

function Assert-Badge($index, $begin, $end, $visible, $reason) {
    $samples = @($rows | Where-Object { $_.ms -ge $begin -and $_.ms -lt $end } | ForEach-Object { $_.strip[$index] })
    $count = @($samples | Where-Object badge).Count
    Write-Output "tab $index $reason badge=$count/$($samples.Count)"
    if ($samples.Count -lt 3 -or $count -ne ([int]$visible * $samples.Count)) {
        throw "Unexpected completion badge for $reason"
    }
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
    @{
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
    } | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath "$root\settings\settings.json"
    if ($Completion) { [IO.File]::WriteAllText("$root\completion", 'on') }
    if ($Active) { [IO.File]::WriteAllText("$root\active", 'on') }
    # Synthetic equivalent of the watcher's quarter-ring protocol. The sender
    # resumes the pulse early so the acceptance test needs no two-minute pause.
    Set-Content -LiteralPath "$root\send.ps1" -Value @'
param($Role)
$ErrorActionPreference = 'Stop'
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
$active = [IO.File]::Exists("$PSScriptRoot\active")
$done = "{0}]9001;LF;Done{1}" -f [char]27, $end
for ($i = 0; $i -le 40; $i++) {
    $delay = $epoch + 600 * $i - [datetimeoffset]::UtcNow.ToUnixTimeMilliseconds()
    if ($delay -gt 0) { Start-Sleep -Milliseconds $delay }
    if ([IO.File]::Exists("$PSScriptRoot\stop")) { break }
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
        if ($Role -eq 'Split' -and $i -in 2,9,16) { [Console]::Write($done) }
        if ($Role -eq 'Partner') {
            if ($i -eq 7) { Send-Frame $amber 4 25 }
            if ($i -eq 14) { Send-Frame $blue 0 0 }
            if ($i -eq 18) { Send-Frame $blue 2 50 }
        }
        continue
    }
    if ($Role -in 'Idle','Partner' -or $i -lt 2) { continue }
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
    $commands = foreach ($role in $roles) {
        $verb = switch ($role) {
            'Pinned' { 'new-tab --tabColor "#3366CC"' }
            'Active' { 'new-tab --tabColor "#F97316"' }
            'Idle' { if ($Outline) { 'new-tab --tabColor "#FFCA45"' } else { 'new-tab' } }
            'Partner' { 'split-pane -V' }
            default { 'new-tab' }
        }
        '{0} --title LF-{1} --suppressApplicationTitle "{2}\pwsh.exe" -NoLogo -NoProfile -NonInteractive -File "{3}\send.ps1" {1}' -f $verb, $role, $PSHOME, $root
    }
    $arguments = '-w new --size 110,12 ' + ($commands -join ' ; ')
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
    $duration = if ($Active) { 15500 } elseif ($Completion) { 12500 } else { 23000 }
    $visits = if ($Active) { 0 } elseif ($Completion) { 1 } else { 3 }
    $rows = while ($true) {
        $ms = [datetimeoffset]::UtcNow.ToUnixTimeMilliseconds() - $epoch
        if ($ms -gt $duration) { break }
        if ($child.HasExited) { throw 'Unexpected early exit.' }
        $verifyIndex = if ($Active) { 3 } else { -1 }
        if ($phase -lt $visits -and $ms -ge (6000 + $phase * 1200)) {
            $null = [TabProbe]::Bounds($handle, $child.Id)
            $verifyIndex = @(0, 1, 3)[$phase]
            $selection = $tabs[$verifyIndex].GetCurrentPattern($pattern)
            $selection.Select()
            Start-Sleep -Milliseconds 85
            if (!$selection.Current.IsSelected) { throw 'Tab selection failed.' }
            $phase++
        }
        [pscustomobject]@{ ms = $ms; strip = @(Read-TabStrip $verifyIndex) }
        Start-Sleep -Milliseconds 115
    }
    if ($Outline) {
        if ($phase -ne $visits) { throw 'Missing selection changes.' }
        Write-Output "PASS selected tab outline (selection changes=$phase)"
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
        Assert-Badge 0 100 1100 $false baseline
        Assert-Badge 0 1700 5900 $true background
        Assert-TabPhase 0 1700 5900 pinned-color clear
        Assert-Badge 0 6350 7150 $false visited
        Assert-Badge 0 7700 9900 $true selected
        Assert-Badge 0 10800 12400 $false expired
        Assert-Badge 1 200 12400 $false ordinary-progress-and-malformed
        Assert-Badge 2 1700 4100 $true inactive-pane
        Assert-Badge 2 4800 9500 $false question-priority
        Assert-Badge 2 9950 10700 $true next-completion
        Assert-Badge 2 11400 12400 $false error-priority
        Assert-Badge 3 100 12400 $false idle
        Write-Output 'PASS Windows tab completion and priority'
        return
    }
    foreach ($index in 0,1,2) {
        Assert-TabPhase $index 1600 5800 first blink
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
Write-Output 'PASS Windows tab attention, ring animation, reminders and reset'
