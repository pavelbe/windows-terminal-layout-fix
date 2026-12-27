# Offline packaging regression: synthetic build files, no Terminal process or compiler.
[CmdletBinding()]
param()
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = Join-Path ([IO.Path]::GetTempPath()) ('wt-package-test-' + [guid]::NewGuid().ToString('N'))
try {
    $source = Join-Path $root 'source'
    $release = Join-Path $source 'bin/x64/Release'
    $layout = Join-Path $release 'WindowsTerminal'
    $null = New-Item -ItemType Directory -Path $layout -Force
    foreach ($name in @('WindowsTerminal.exe','OpenConsole.exe','TerminalApp.dll',
        'Microsoft.Terminal.Control.dll','Microsoft.Terminal.Settings.Model.dll',
        'Microsoft.Terminal.Settings.Editor.dll','Microsoft.Terminal.UI.dll',
        'Microsoft.Terminal.UI.Markdown.dll','Microsoft.UI.Xaml.dll',
        'TerminalConnection.dll','TerminalThemeHelpers.dll')) {
        Set-Content -LiteralPath (Join-Path $layout $name) -Value 'synthetic runtime'
    }
    foreach ($name in @('Microsoft.Terminal.Control/Microsoft.Terminal.Control.pri',
        'Microsoft.Terminal.Control.Lib/Microsoft.Terminal.Control.pri',
        'Microsoft.Terminal.UI/Microsoft.Terminal.UI.pri','TerminalCore/Microsoft.Terminal.Core.pri',
        'TerminalConnection/Microsoft.Terminal.TerminalConnection.pri',
        'Microsoft.Terminal.Settings.Model/Microsoft.Terminal.Settings.Model.pri',
        'Microsoft.Terminal.Settings.Model.Lib/Microsoft.Terminal.Settings.Model.pri',
        'TerminalApp/TerminalApp.pri','TerminalAppLib/TerminalApp.pri',
        'Microsoft.Terminal.Settings.Editor/Microsoft.Terminal.Settings.Editor.pri',
        'Microsoft.Terminal.UI.Markdown/Microsoft.Terminal.UI.Markdown.pri',
        'TerminalSettingsAppAdapterLib/TerminalSettingsAppAdapterLib.pri',
        'WindowsTerminal/_xaml/resources.pri')) {
        $path = Join-Path $release $name
        $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($path))
        Set-Content -LiteralPath $path -Value 'synthetic resources'
    }
    $null = New-Item -ItemType Directory -Path (Join-Path $source 'build/scripts') -Force
    Set-Content -LiteralPath (Join-Path $source 'build/scripts/Merge-PriFiles.ps1') -Value @'
param($Path, $OutputPath)
Set-Content -LiteralPath $OutputPath -Value 'synthetic merged resources'
'@
    Set-Content -LiteralPath (Join-Path $source 'LICENSE') -Value 'synthetic license'
    Set-Content -LiteralPath (Join-Path $release 'OpenConsoleProxy.dll') -Value 'synthetic proxy'
    $settings = Join-Path $root 'reviewed.json'
    Set-Content -LiteralPath $settings -Value '{"profiles":{"list":[]}}'
    foreach ($privateName in @('settings/state.json', 'sub/SeTTiNgs/saved.txt', 'sub/BUFFER_1.TXT', 'test.binlog')) {
        $sentinel = Join-Path $layout $privateName
        $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($sentinel))
        Set-Content -LiteralPath $sentinel -Value 'PRIVATE_SESSION'
        $destination = Join-Path $root 'rejected'
        $failure = $null
        try { & (Join-Path $PSScriptRoot 'Package-ClipboardCandidate.ps1') -SourceRoot $source -SettingsFile $settings -Destination $destination }
        catch { $failure = $_ }
        if ($null -eq $failure -or $failure.Exception.Message -notmatch 'settings directory|session state' -or
            (Test-Path -LiteralPath $destination) -or (Test-Path -LiteralPath (Join-Path $layout 'resources.pri'))) {
            throw "DIRTY_LAYOUT: expected refusal of $privateName before PRI or candidate writes"
        }
        Remove-Item -LiteralPath (Join-Path $layout ($privateName.Split('/')[0])) -Recurse -Force
    }
    $destination = Join-Path $root 'accepted'
    & (Join-Path $PSScriptRoot 'Package-ClipboardCandidate.ps1') -SourceRoot $source -SettingsFile $settings -Destination $destination
    foreach ($name in @('WindowsTerminal.exe','resources.pri','OpenConsoleProxy.dll','LICENSE','.portable','settings/settings.json')) {
        if (-not (Test-Path -LiteralPath (Join-Path $destination $name) -PathType Leaf)) { throw "Missing candidate file: $name" }
    }
    if ((Get-Content -LiteralPath (Join-Path $destination 'settings/settings.json') -Raw) -ne
        (Get-Content -LiteralPath $settings -Raw)) { throw 'Reviewed settings changed' }
    Write-Host 'PASS: dirty layout refused before writes; clean candidate includes only the reviewed settings'

    # Verify the shared gate is called by every pinned recipe, including plan mode.
    $recipes = @(Get-ChildItem -LiteralPath $PSScriptRoot -Filter 'Package-*.ps1' -File |
        Where-Object Name -NE 'Package-ClipboardCandidate.ps1')
    if ($recipes.Count -lt 22 -or 'Package-AttnCandidate8-20261226.ps1' -notin $recipes.Name -or
        'Package-AttnCandidate9-20261226.ps1' -notin $recipes.Name -or
        'Package-AttnCandidate10-20261226.ps1' -notin $recipes.Name -or
        'Package-AttnCandidate11-20261226.ps1' -notin $recipes.Name -or
        'Package-AttnCandidate12-20261226.ps1' -notin $recipes.Name -or
        'Package-AttnCandidate13-20261226.ps1' -notin $recipes.Name -or
        'Package-AttnCandidate14-20261227.ps1' -notin $recipes.Name -or
        'Package-AttnCandidate15-20261227.ps1' -notin $recipes.Name -or
        'Package-AttnCandidate16-20261227.ps1' -notin $recipes.Name -or
        'Package-AttnCandidate17-20261227.ps1' -notin $recipes.Name -or
        'Package-AttnCandidate18-20261227.ps1' -notin $recipes.Name -or
        'Package-AttnCandidate19-20261227.ps1' -notin $recipes.Name) {
        throw 'Copy all pinned recipes including attn8 through attn19 into the offline test directory.'
    }
    foreach ($recipe in $recipes) {
        $tokens = $null
        $parseErrors = $null
        $ast = [Management.Automation.Language.Parser]::ParseFile($recipe.FullName, [ref]$tokens, [ref]$parseErrors)
        if ($parseErrors.Count) { throw "Syntax error in $recipe" }
        $commands = @($ast.EndBlock.Statements | ForEach-Object { $_.Extent.Text })
        $gate = [array]::IndexOf($commands, '& (Join-Path $PSScriptRoot ''PackagePreflight.ps1'') -Package $msix, $xaml')
        $firstWrite = $commands.Where({ $_ -match '^(if \(-not \$Run\)|New-Item |& \$makeAppx )' }, 'First')
        if ($gate -lt 0 -or !$firstWrite.Count -or $gate -ge [array]::IndexOf($commands, $firstWrite[0])) {
            throw "$($recipe.Name) must check packages before plan, destination and extraction"
        }
    }
    Write-Host "PASS: $($recipes.Count) pinned recipes call the preflight before plan and writes"
    $clean = Join-Path $root 'clean.appx'
    $zip = [IO.Compression.ZipFile]::Open($clean, [IO.Compression.ZipArchiveMode]::Create)
    try { $null = $zip.CreateEntry('resources.pri') }
    finally { $zip.Dispose() }
    $preflight = Join-Path $PSScriptRoot 'PackagePreflight.ps1'
    & $preflight -Package $clean
    foreach ($entryName in @('settings/', 'settings/state.json', 'Settings\SETTINGS.JSON', 'settings',
            './settings/file', 'lib/SeTTings/file', 'settings./state.json', 'BUFFER_2.TXT', 'archive.dmp')) {
        $zipPath = Join-Path $root ([guid]::NewGuid().ToString('N') + '.msix')
        $zip = [IO.Compression.ZipFile]::Open($zipPath, [IO.Compression.ZipArchiveMode]::Create)
        try { $null = $zip.CreateEntry($entryName) }
        finally { $zip.Dispose() }
        $failure = $null
        try { & $preflight -Package $clean, $zipPath }
        catch { $failure = $_ }
        if ($null -eq $failure -or $failure.Exception.Message -notmatch 'settings directory|session state') {
            throw "Package preflight did not refuse: $entryName"
        }
    }
    Write-Host 'PASS: clean package accepted and private entries refused before extraction'
}
finally { if (Test-Path -LiteralPath $root) { Remove-Item -LiteralPath $root -Recurse -Force } }
