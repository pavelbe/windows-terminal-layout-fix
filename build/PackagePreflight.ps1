#Requires -Version 7.4
# Read-only guard shared by all layout, MSIX and XAML AppX recipes.
[CmdletBinding()]
param(
    [Parameter(Mandatory, ParameterSetName = 'Package')][string[]]$Package,
    [Parameter(Mandatory, ParameterSetName = 'Layout')][string]$Layout
)
$ErrorActionPreference = 'Stop'

function Assert-CleanName([string]$Name) {
    foreach ($part in $Name.Replace('\', '/').Split('/')) {
        $base = $part.TrimEnd(' ', '.')
        if ($base -ieq 'settings') {
            throw 'Input contains a settings directory. Refusing packaging before writes.'
        }
        if ($base -match '^(state\.json|(?:buffer|elevated)_.*\.txt)$|\.(bak|dmp|etl|log|binlog)$') {
            throw 'Input contains private session state. Refusing packaging before writes.'
        }
    }
}

if ($PSCmdlet.ParameterSetName -eq 'Layout') {
    foreach ($item in Get-ChildItem -LiteralPath $Layout -Recurse -Force) {
        Assert-CleanName $item.Name
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw 'Use a clean build layout without linked files or directories.'
        }
    }
}
else {
    foreach ($path in $Package) {
        $archive = [IO.Compression.ZipFile]::OpenRead($path)
        try {
            foreach ($entry in $archive.Entries) { Assert-CleanName $entry.FullName }
        }
        finally { $archive.Dispose() }
    }
}
