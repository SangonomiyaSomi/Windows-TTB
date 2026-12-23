#Requires -Version 5.1
# DESTRUCTIVE manual experiment: invoke the user-facing restart .cmd, wait, then inspect the log.
# Open File Explorer windows will be closed. Run the production script directly for normal use.
param([switch]$Force)
. (Join-Path $PSScriptRoot 'common.ps1')
if (-not $Force) {
    Write-Host 'Refused: this experiment restarts explorer. Re-run with -Force to confirm.'
    exit 2
}
Assert-TaskbarRuntime
$ErrorActionPreference = 'Stop'

$old = @((Get-Process explorer).Id)
$cmd = Join-Path $script:RepoRoot 'scripts\重启资源管理器并应用透明.cmd'
$p = Start-Process -FilePath cmd.exe -ArgumentList '/c', ('"' + $cmd + '"') -Wait -PassThru -WindowStyle Hidden
Write-Host ("cmd exit=" + $p.ExitCode + " old=" + ($old -join ','))
Start-Sleep -Seconds 22
$new = @((Get-Process explorer).Id)
Write-Host ("new pid=" + ($new -join ','))
if (Test-Path -LiteralPath $script:LogFile -PathType Leaf) {
    Get-Content -LiteralPath $script:LogFile -Tail 8
} else {
    Write-Host "No log written at $script:LogFile"
}
