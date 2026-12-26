#Requires -Version 7.4

[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Destination,
    [string]$SourceRoot = 'C:\Users\Pavel\Source\terminal-v1.25.3551.0',
    [string]$ExpectedIcon = (Join-Path $PSScriptRoot '..\assets\terminal-lf-square.ico'),
    [switch]$Run
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
if (-not $IsWindows) { throw 'Run this recipe with PowerShell 7.4+ on Windows.' }
$Destination = [System.IO.Path]::GetFullPath($Destination)
if ($Destination -notmatch '^[A-Za-z]:\\') { throw 'Use a local Windows destination.' }
if (Test-Path -LiteralPath $Destination) { throw 'Destination already exists; preserve it and choose a new directory.' }
$SourceRoot = [System.IO.Path]::GetFullPath($SourceRoot)
$packageRoot = Join-Path $SourceRoot 'src\cascadia\CascadiaPackage\AppPackages\CascadiaPackage_1.25.3551.0_x64_Test'
$msix = Join-Path $packageRoot 'CascadiaPackage_1.25.3551.0_x64.msix'
$xaml = Join-Path $packageRoot 'Dependencies\x64\Microsoft.UI.Xaml.2.8.appx'
$scripts = Join-Path $SourceRoot 'build\scripts'
$buildReceipt = Join-Path $env:LOCALAPPDATA 'TerminalLayoutFix\BuildLogs\WT-v1.25.3551.0\20261226-035226-e9e7f1f4fab548cfbe90c6343cea1ee7\build-receipt.json'
$iconVerifier = Join-Path $PSScriptRoot 'Test-EmbeddedIcon.ps1'
$makeAppx = 'C:\Program Files (x86)\Windows Kits\10\bin\10.0.26100.0\x64\MakeAppx.exe'
$pins = [ordered]@{
    (Join-Path $PSScriptRoot 'PackagePreflight.ps1') = '325c9207c4f53710e35a1ac54b8bcbd4122c296a985cfa79e52dc54ca146c4cb'
    $iconVerifier = '4230927d536f0c4872018a39137e49e1be08579bef0ee8d5c2960ff7d634a1bd'
    $ExpectedIcon = '6a0a1ab4c869add88fd38761d945563d35d4836751e2fd38c040a7329b10cade'
    $buildReceipt = '4c6a68f103566fea316cdd4a7e9bf8039051f794c4ef35adc576fbdd1c530404'
    $msix = 'e80822cd4fc35e267bbb6046204319cc422d6942e40056972053c83586340ac2'
    $xaml = '0c1d46883629a75bff7881661e4bb8ac2510983f9341f35d87dc63702cb85118'
    (Join-Path $scripts 'New-UnpackagedTerminalDistribution.ps1') = 'd30bdd45862e44855f505a4339cabc2a1abcfbd1ea3a12bcef9eec10dc4fa7bd'
    (Join-Path $scripts 'Merge-TerminalAndXamlResources.ps1') = 'f1feae943935f651cd133d8126dd3ac6431a70785e1440c88fe364c207708ea3'
    (Join-Path $scripts 'Merge-PriFiles.ps1') = 'e00337d397c642ebf95bfafc0e996ed245c1e54ff5c3eafb3463b49f96b7805e'
}
foreach ($path in $pins.Keys) {
    if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ine $pins[$path]) {
        throw "Pinned LF packaging input differs: $path. Rebind a new build before packaging."
    }
}
& (Join-Path $PSScriptRoot 'PackagePreflight.ps1') -Package $msix, $xaml
if (-not (Test-Path -LiteralPath $makeAppx -PathType Leaf)) { throw 'Required Windows SDK MakeAppx is absent.' }
if (-not $Run) {
    [ordered]@{ mode = 'plan-only'; destination = $Destination; verifiedInputs = $pins; launchesApp = $false } | ConvertTo-Json
    exit 0
}

# This upstream chain operates only on new temporary extraction directories.
# Native failures (including MakePri) must terminate before a runtime is accepted.
# Reserve this run's destination: upstream itself suppresses an existing-dir error.
New-Item -ItemType Directory -Path $Destination -ErrorAction Stop | Out-Null
Set-Location -LiteralPath $SourceRoot
[System.Environment]::CurrentDirectory = $SourceRoot
$extraction = Join-Path ([IO.Path]::GetTempPath()) ('lf-package-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $extraction -ErrorAction Stop | Out-Null
& $makeAppx unpack /p $msix /d $extraction /o | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'MSIX extraction failed.' }
if (Test-Path -LiteralPath (Join-Path $extraction 'settings')) {
    throw 'Extracted layout contains private settings; refusing packaging.'
}
$result = @(& (Join-Path $scripts 'New-UnpackagedTerminalDistribution.ps1') -TerminalLayout $extraction -XamlAppX $xaml -MakeAppxPath $makeAppx -Destination $Destination -PortableMode)
if ($result.Count -ne 1 -or $result[0] -isnot [System.IO.DirectoryInfo]) {
    throw 'Packaging did not return one runtime directory. Preserve partial output; do not use it.'
}
$runtime = Join-Path $Destination $result[0].Name
if (Test-Path -LiteralPath $runtime) { throw 'Runtime destination already exists.' }
Move-Item -LiteralPath $result[0].FullName -Destination $runtime -ErrorAction Stop
foreach ($name in @('WindowsTerminal.exe', 'TerminalApp.dll', 'TerminalConnection.dll', 'OpenConsole.exe', 'resources.pri', 'Microsoft.UI.Xaml.dll', '.portable')) {
    if (!(Test-Path -LiteralPath (Join-Path $runtime $name) -PathType Leaf)) { throw "Missing runtime file: $name" }
}
$iconVerification = & $iconVerifier -TerminalExe (Join-Path $runtime 'WindowsTerminal.exe') -ExpectedIcon $ExpectedIcon
$inventory = @(Get-ChildItem -LiteralPath $runtime -Recurse -File | Sort-Object FullName | ForEach-Object {
    [ordered]@{ path = [IO.Path]::GetRelativePath($runtime, $_.FullName); bytes = $_.Length; sha256 = (Get-FileHash -LiteralPath $_.FullName).Hash.ToLowerInvariant() }
})
# The verified runtime has its own files. Retain the extraction on earlier failures.
Remove-Item -LiteralPath $extraction -Recurse -Force -ErrorAction Stop
if (Test-Path -LiteralPath $extraction) { throw 'Temporary MSIX extraction cleanup failed.' }
$receipt = [ordered]@{
    status = 'PACKAGED_NOT_LAUNCHED'
    embeddedIcon = $iconVerification
    createdUtc = [DateTime]::UtcNow.ToString('o')
    buildReceiptSha256 = $pins[$buildReceipt]
    inputs = $pins
    runtimePath = $runtime
    files = $inventory
    archiveCreated = $false
    extractionPath = $extraction
    extractionRemoved = $true
}
$receipt | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $Destination 'package-receipt.json') -Encoding utf8NoBOM
$receipt | ConvertTo-Json -Depth 4
