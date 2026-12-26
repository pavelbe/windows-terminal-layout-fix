#Requires -Version 7.0
# Run only the logging helpers with short-lived local processes, without a build.
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$file = Join-Path $PSScriptRoot 'Build-StableCandidate-20261026.ps1'
$tokens = $errors = $null
$ast = [Management.Automation.Language.Parser]::ParseFile($file, [ref]$tokens, [ref]$errors)
if ($errors.Count) { throw $errors[0] }
foreach ($name in 'Save-Receipt', 'Invoke-LoggedProcess') {
    $nodes = $ast.FindAll({
        param($node)
        $node -is [Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -eq $name
    }, $false)
    if ($nodes.Count -ne 1) { throw "Expected one function named $name" }
    . ([scriptblock]::Create($nodes[0].Extent.Text))
}

$RunDirectory = Join-Path ([IO.Path]::GetTempPath()) ("lf-phase-" + [guid]::NewGuid())
$ReceiptPath = Join-Path $RunDirectory 'receipt.json'
$Receipt = @{ phases = [Collections.Generic.List[object]]::new() }
$launch = @{ Executable = (Get-Process -Id $PID).Path; WorkingDirectory = $RunDirectory }
$flags = @('-NoProfile', '-NonInteractive', '-Command')
$null = New-Item -ItemType Directory -Path $RunDirectory
try {
    Invoke-LoggedProcess @launch -Name ok -Arguments ($flags + '"captured"')
    if ((Get-Content "$RunDirectory/ok.stdout.log" -Raw).Trim() -ne 'captured') { throw 'Output lost.' }
    try {
        Invoke-LoggedProcess @launch -Name failure -Arguments ($flags + 'exit 7') -TimeoutSeconds 10
    } catch { if ($_.Exception.Message -notlike '*exit code 7*') { throw } }
    try {
        Invoke-LoggedProcess @launch -Name stalled -Arguments ($flags + 'Start-Sleep -Seconds 6') -TimeoutSeconds 2
        throw 'A stalled test runner escaped its deadline.'
    } catch [TimeoutException] {}
    $saved = (Get-Content $ReceiptPath -Raw | ConvertFrom-Json).phases
    if (($saved.status -join ',') -ne 'SUCCEEDED,FAILED,TIMED_OUT' -or
        $saved[1].exitCode -ne 7 -or !$saved[2].finishedUtc -or !$saved[2].failure) {
        throw 'Incorrect build phase receipt.'
    }
    Write-Output 'PASS build output capture, nonzero exit and bounded test timeout'
} finally {
    Remove-Item -LiteralPath $RunDirectory -Recurse -Force
}
