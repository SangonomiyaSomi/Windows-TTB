#Requires -Version 5.1
# Manual experiment: inject with the minimal TAPOneShot probe and compare screenshots.
# Changes the taskbar to transparent. Captures go to artifacts/experiments/.
param([switch]$Force)
. (Join-Path $PSScriptRoot 'common.ps1')
if (-not $Force) {
    Write-Host 'Refused: this experiment changes the taskbar appearance. Re-run with -Force to confirm.'
    exit 2
}
Assert-TaskbarRuntime
$ErrorActionPreference = 'Stop'
$probe = Get-TapOneShotPath

[void](Save-ScreenCapture '20-before')
& $probe $script:ExplorerTap 'clear' '00000000'
Write-Host "TAPOneShot exit=$LASTEXITCODE"
Start-Sleep -Milliseconds 1000
[void](Save-ScreenCapture '21-tap-clear')
(Get-Process explorer).Modules | Where-Object { $_.ModuleName -like '*ExplorerTAP*' } | Select-Object ModuleName, FileName | Format-List
Write-Host ("explorer_procs=" + @(Get-Process explorer).Count)
