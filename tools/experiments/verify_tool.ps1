#Requires -Version 5.1
# Manual experiment: exercise TaskbarClear default/clear/border0 while capturing screenshots.
# Changes the live taskbar appearance. Captures go to artifacts/experiments/.
param([switch]$Force)
. (Join-Path $PSScriptRoot 'common.ps1')
if (-not $Force) {
    Write-Host 'Refused: this experiment changes the taskbar appearance. Re-run with -Force to confirm.'
    exit 2
}
Assert-TaskbarRuntime
$ErrorActionPreference = 'Stop'

& $script:TaskbarClear 'default'
Start-Sleep -Milliseconds 1200; [void](Save-ScreenCapture '50-tool-default')
& $script:TaskbarClear 'clear'
Start-Sleep -Milliseconds 1200; [void](Save-ScreenCapture '51-tool-clear')
& $script:TaskbarClear 'border0'
Start-Sleep -Milliseconds 800; [void](Save-ScreenCapture '52-tool-clear-noline')
if (Test-Path -LiteralPath $script:LogFile -PathType Leaf) {
    Get-Content -LiteralPath $script:LogFile -Tail 30
} else {
    Write-Host "No log written at $script:LogFile"
}
Write-Host '--- explorer modules ---'
(Get-Process explorer).Modules | Where-Object { $_.ModuleName -like '*ExplorerTAP*' } | Select-Object ModuleName, FileName | Format-List
