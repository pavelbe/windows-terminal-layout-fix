#Requires -Version 7.4
# Test only disposable copies. -Run also opens two temporary maximized windows.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$PackageDirectory,
    [Parameter(Mandatory)][string]$ReceiptSha256,
    [switch]$Run
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = Join-Path ([IO.Path]::GetTempPath()) ('lf-pair-' + [guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $root
$children = @()
try {
    $id = '{' + [guid]::NewGuid() + '}'
    $settings = Join-Path $root 'input.json'
    $inputText = @{
        defaultProfile = $id
        firstWindowPreference = 'persistedLayoutAndContent'
        windowingBehavior = 'useAnyExisting'
        launchMode = 'maximized'
        profiles = @{ list = @(@{
            name = 'LF monitor check'
            guid = $id
            closeOnExit = 'always'
            bellStyle = 'none'
            commandline = '"{0}\pwsh.exe" -NoLogo -NoProfile -NonInteractive -Command "Start-Sleep -Seconds 8"' -f $PSHOME
        }) }
    } | ConvertTo-Json -Depth 6
    [IO.File]::WriteAllText($settings, $inputText)
    $arguments = @{
        PackageDirectory = $PackageDirectory
        ReceiptSha256 = $ReceiptSha256
        Destination = "$root\Pair"
        ShortcutDirectory = $root
        SettingsFile = $settings
        Name = 'LF probe'
    }
    $make = "$PSScriptRoot\New-MonitorPair.ps1"
    $planned = @(& $make @arguments)
    if ($planned.Count -ne 2 -or (Test-Path $arguments.Destination) -or (Get-ChildItem $root -Filter '*.lnk')) {
        throw 'Plan must describe two sides without writes.'
    }
    # The second shortcut collides. Even the first must remain uncreated.
    [IO.File]::WriteAllText($planned[1].shortcut, 'sentinel')
    try {
        $null = & $make @arguments -Run
        throw 'Missed collision.'
    } catch { if ($_.Exception.Message -notlike 'Preserve the existing shortcut *') { throw } }
    if ((Test-Path $arguments.Destination) -or (Test-Path $planned[0].shortcut) -or
        [IO.File]::ReadAllText($planned[1].shortcut) -cne 'sentinel') { throw 'Unexpected write.' }
    [IO.File]::Delete($planned[1].shortcut)
    $pair = @(& $make @arguments -Run)
    if ($pair.Count -ne 2 -or $pair[0].position -eq $pair[1].position -or
        (Get-FileHash $pair[0].icon).Hash -eq (Get-FileHash $pair[1].icon).Hash) { throw 'Expected distinct sides.' }
    $shell = New-Object -ComObject WScript.Shell
    foreach ($side in $pair) {
        $link = $shell.CreateShortcut($side.shortcut)
        if ($link.TargetPath -ine "$($side.folder)\WindowsTerminal.exe" -or $link.Arguments -or
            $link.IconLocation -ine "$($side.icon),0") { throw 'Incorrect link.' }
        $json = [IO.File]::ReadAllText("$($side.folder)\settings\settings.json")
        $needle = [Environment]::NewLine + '    "initialPosition": "' + $side.position + '",'
        if (!$json.StartsWith('{' + $needle) -or $json.Remove(1, $needle.Length) -cne $inputText) {
            throw 'Unexpected change to settings.'
        }
    }
    $default = & "$PSScriptRoot\New-PortableShortcut.ps1" -TerminalExe $link.TargetPath -ShortcutPath "$root\Default.lnk" | ConvertFrom-Json
    if ($default.icon -ine "$($link.TargetPath),0") { throw 'Default shortcut lost its EXE icon.' }
    Write-Output 'PASS plan, collision before writes, settings, paired icons and default shortcut'
    if (!$Run) { return }

    Add-Type -AssemblyName UIAutomationClient,UIAutomationTypes
    Add-Type 'using System; using System.Runtime.InteropServices; public class LFPairWindow {
        [DllImport("user32.dll")] public static extern bool IsZoomed(IntPtr hwnd);
    }'
    $auto = [Windows.Automation.AutomationElement]
    $taskbar = $auto::RootElement.FindFirst([Windows.Automation.TreeScope]::Children,
        [Windows.Automation.PropertyCondition]::new($auto::ClassNameProperty, 'Shell_TrayWnd'))
    foreach ($side in $pair) {
        $exe = "$($side.folder)\WindowsTerminal.exe"
        $null = $shell.Run('"' + $side.shortcut + '"', 1, $false)
        $limit = [datetime]::UtcNow.AddSeconds(7)
        do {
            Start-Sleep -Milliseconds 150
            $child = Get-Process WindowsTerminal -ErrorAction SilentlyContinue | Where-Object Path -EQ $exe
            if ([datetime]::UtcNow -gt $limit) { throw "No maximized window for $exe" }
        } until ($child -and $child.MainWindowHandle -and [LFPairWindow]::IsZoomed($child.MainWindowHandle))
        $children += $child
        $expected = [Windows.Forms.Screen]::FromPoint([Drawing.Point]::new([int]$side.position.Split(',')[0], [int]$side.position.Split(',')[1]))
        $actual = [Windows.Forms.Screen]::FromHandle($child.MainWindowHandle)
        if ($actual.DeviceName -ne $expected.DeviceName) { throw "Wrong monitor for $exe" }
        Write-Output "$($side.side) PID=$($child.Id) $($actual.DeviceName) maximized $($actual.Bounds)"
    }
    foreach ($child in $children) {
        $query = [Windows.Automation.PropertyCondition]::new($auto::AutomationIdProperty, "Appid: $($child.Path)")
        $button = $taskbar.FindFirst([Windows.Automation.TreeScope]::Descendants, $query)
        if (!$button -or $child.HasExited) { throw 'Missing separate taskbar button.' }
        Write-Output "Taskbar PID=$($child.Id) X=$($button.Current.BoundingRectangle.X)"
    }
    Write-Output 'PASS two distinct maximized windows and taskbar buttons'
} finally {
    foreach ($child in $children) {
        if (!$child.WaitForExit(15000)) { throw "Test process still active. Preserved $root" }
    }
    if (Get-Process WindowsTerminal,OpenConsole -ErrorAction SilentlyContinue |
        Where-Object { $_.Path -and $_.Path.StartsWith("$root\", [StringComparison]::OrdinalIgnoreCase) }) {
        throw "Fixture still active. Preserved $root"
    }
    Remove-Item -LiteralPath $root -Recurse -Force
}
