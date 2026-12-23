#Requires -Version 5.1
# DESTRUCTIVE manual experiment: run TaskbarClear's restart mode, then capture before/after screenshots.
# Open File Explorer windows will be closed. Captures go to artifacts/experiments/.
param([switch]$Force)
. (Join-Path $PSScriptRoot 'common.ps1')
if (-not $Force) {
    Write-Host 'Refused: this experiment restarts explorer. Re-run with -Force to confirm.'
    exit 2
}
Assert-TaskbarRuntime
$ErrorActionPreference = 'Stop'

$old = @((Get-Process explorer).Id)
[void](Save-ScreenCapture '70-before-restart')
$sw = [Diagnostics.Stopwatch]::StartNew()
$p = Start-Process -FilePath $script:TaskbarClear -ArgumentList 'restart', '00000000', '--noline' -Wait -PassThru
$sw.Stop()
$new = @((Get-Process explorer).Id)
Write-Host ("restart exit=" + $p.ExitCode + " elapsed=" + $sw.ElapsedMilliseconds + "ms old=" + ($old -join ',') + " new=" + ($new -join ','))
Start-Sleep -Milliseconds 800
[void](Save-ScreenCapture '71-after-restart')
if (Test-Path -LiteralPath $script:LogFile -PathType Leaf) {
    Get-Content -LiteralPath $script:LogFile -Tail 12
} else {
    Write-Host "No log written at $script:LogFile"
}
