#Requires -Version 7.4
# Create independent portable instances from a verified LF inventory. No launch or pin.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$PackageDirectory,
    [Parameter(Mandatory)][ValidatePattern('^[0-9a-f]{64}$')][string]$ReceiptSha256,
    [Parameter(Mandatory)][string]$Destination,
    [string]$ShortcutDirectory = [Environment]::GetFolderPath('DesktopDirectory'),
    [string]$SettingsFile = (Join-Path $PSScriptRoot '..\settings\settings.json'),
    [ValidatePattern('^[\w .-]+$')][string]$Name = 'Terminal LF Attn9',
    [switch]$Run
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if (!$IsWindows) { throw 'Use an interactive Windows desktop.' }

# Original square shortcut glyphs. Leave the embedded application icon intact.
function New-SideIcon([bool]$left, [string]$output) {
    $bmp = [Drawing.Bitmap]::new(512, 512)
    $g = [Drawing.Graphics]::FromImage($bmp)
    $box = [Drawing.Drawing2D.GraphicsPath]::new()
    $ink = [Drawing.ColorTranslator]::FromHtml('#10182B')
    $pen = [Drawing.Pen]::new($ink, 2.8)
    $fill = if ($left) { '#34E5CC' } else { '#B69AFF' }
    $brush = [Drawing.SolidBrush]::new([Drawing.ColorTranslator]::FromHtml($fill))
    $png = "$output.png"
    try {
        $g.SmoothingMode = 'AntiAlias'
        $g.ScaleTransform(16, 16)
        $box.AddArc(0,0,10,10,180,90)
        $box.AddArc(22,0,10,10,270,90)
        $box.AddArc(22,22,10,10,0,90)
        $box.AddArc(0,22,10,10,90,90)
        $box.CloseFigure()
        $g.FillPath($brush, $box)
        $pen.StartCap = $pen.EndCap = 'Round'
        $g.DrawLine($pen, 6,4, 10,7)
        $g.DrawLine($pen, 10,7, 6,10)
        $g.DrawLine($pen, 14,10, 20,10)
        $pen.Width = 4
        $tip = if ($left) { 6 } else { 26 }
        $elbow = if ($left) { 12 } else { 20 }
        $g.DrawLine($pen, 6,21, 26,21)
        $g.DrawLine($pen, $tip,21, $elbow,15)
        $g.DrawLine($pen, $tip,21, $elbow,27)
        $bmp.Save($png, [Drawing.Imaging.ImageFormat]::Png)
        $null = & "$PSScriptRoot\New-LayoutFixIcon.ps1" -SourcePng $png -OutputIco $output
        [IO.File]::Delete($png)
    } finally {
        $brush.Dispose()
        $pen.Dispose()
        $box.Dispose()
        $g.Dispose()
        $bmp.Dispose()
    }
}

$PackageDirectory = [IO.Path]::GetFullPath($PackageDirectory)
$Destination = [IO.Path]::GetFullPath($Destination)
$ShortcutDirectory = [IO.Path]::GetFullPath($ShortcutDirectory)
foreach ($dir in $PackageDirectory, $Destination, $ShortcutDirectory) {
    if ($dir -notmatch '^[a-z]:\\') { throw 'Use local Windows paths.' }
}
if (Test-Path -LiteralPath $Destination) { throw 'Use a new pair directory.' }
if (![IO.Directory]::Exists($ShortcutDirectory)) { throw 'Shortcut directory is missing.' }

# Never enumerate a live settings folder. Only the verified inventory and
# the separately reviewed JSON are inputs, even after the source has been used.
$receipt = [IO.File]::ReadAllBytes((Join-Path $PackageDirectory 'package-receipt.json'))
if ([Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($receipt)) -ine $ReceiptSha256) {
    throw 'Unexpected receipt.'
}
$files = ([Text.Encoding]::UTF8.GetString($receipt) | ConvertFrom-Json).files
$source = Join-Path $PackageDirectory 'terminal-1.25.3551.0'
foreach ($file in '.portable', 'WindowsTerminal.exe', 'TerminalApp.dll', 'Microsoft.Terminal.Control.dll') {
    if ($file -notin $files.path) { throw "Missing $file." }
}
foreach ($entry in $files) {
    if ($entry.path -notmatch '^[\w.{}-]+(\\[\w.{}-]+)*$' -or
        $entry.path -match '(^|\\)(settings|\.+|[^\\]*\.)(\\|$)') { throw 'Unexpected runtime path.' }
    if ((Get-FileHash -LiteralPath (Join-Path $source $entry.path)).Hash -ine $entry.sha256) {
        throw "Unexpected source file $($entry.path)"
    }
}

$json = [IO.File]::ReadAllText([IO.Path]::GetFullPath($SettingsFile))
$settings = $json | ConvertFrom-Json -AsHashtable
if (!$json.StartsWith('{') -or $settings.Contains('initialPosition') -or $settings.launchMode -ne 'maximized') {
    throw 'Use the reviewed maximized settings without an initialPosition override.'
}
Add-Type -AssemblyName System.Windows.Forms
if (!('LFPairDpi' -as [type])) {
    Add-Type 'using System; using System.Runtime.InteropServices; public class LFPairDpi {
        [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr c);
    }'
}
$old = [LFPairDpi]::SetThreadDpiAwarenessContext([IntPtr](-4))
try {
    $areas = @([Windows.Forms.Screen]::AllScreens.WorkingArea | Sort-Object Left)
} finally { $null = [LFPairDpi]::SetThreadDpiAwarenessContext($old) }
if ($areas.Count -ne 2 -or $areas[0].Right -gt $areas[1].Left) { throw 'Expected two side-by-side monitors.' }
$plan = foreach ($i in 0,1) {
    $side = @('Left','Right')[$i]
    $label = @('Левый','Правый')[$i]
    $link = Join-Path $ShortcutDirectory "$Name — $label.lnk"
    if (Test-Path -LiteralPath $link) { throw "Preserve the existing shortcut $link" }
    [pscustomobject]@{
        side = $side
        position = ('{0},{1}' -f ($areas[$i].Left + 40), ($areas[$i].Top + 40))
        folder = Join-Path $Destination $side
        icon = Join-Path $Destination "$side.ico"
        shortcut = $link
    }
}
$plan
if (!$Run) { return }

$null = New-Item -ItemType Directory -Path $Destination
foreach ($item in $plan) {
    foreach ($entry in $files) {
        $target = Join-Path $item.folder $entry.path
        $null = [IO.Directory]::CreateDirectory((Split-Path $target))
        [IO.File]::Copy((Join-Path $source $entry.path), $target, $false)
        if ((Get-FileHash -LiteralPath $target).Hash -ine $entry.sha256) { throw "Copy mismatch in $target" }
    }
    # Keep launch arguments empty. With persisted layouts an explicit command
    # line also requests a new tab or window during restoration.
    $null = New-Item -ItemType Directory -Path "$($item.folder)\settings"
    $newline = if ($json.StartsWith("{`r`n")) { "`r`n" } else { "`n" }
    $text = $json.Insert(1, ($newline + '    "initialPosition": "' + $item.position + '",'))
    $path = Join-Path $item.folder 'settings\settings.json'
    [IO.File]::WriteAllText($path, $text)
    if ([IO.File]::ReadAllText($path) -cne $text) { throw 'Settings mismatch.' }
    New-SideIcon ($item.side -eq 'Left') $item.icon
}
foreach ($item in $plan) {
    $exe = Join-Path $item.folder 'WindowsTerminal.exe'
    $null = & "$PSScriptRoot\New-PortableShortcut.ps1" -TerminalExe $exe -ShortcutPath $item.shortcut -IconPath $item.icon -Description ([IO.Path]::GetFileNameWithoutExtension($item.shortcut))
}
