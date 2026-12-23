#Requires -Version 5.1
# DESTRUCTIVE manual experiment: TAPOneShot acrylic/border/default sequence, force-restart explorer,
# then re-inject to show that the appearance is lost with the explorer session.
# Open File Explorer windows will be closed. Captures go to artifacts/experiments/.
param([switch]$Force)
. (Join-Path $PSScriptRoot 'common.ps1')
if (-not $Force) {
    Write-Host 'Refused: this experiment changes the taskbar and force-restarts explorer. Re-run with -Force to confirm.'
    exit 2
}
Assert-TaskbarRuntime
$ErrorActionPreference = 'Stop'
$probe = Get-TapOneShotPath
$dll = $script:ExplorerTap

& $probe $dll 'acrylic' '99202020'
Start-Sleep -Milliseconds 900
[void](Save-ScreenCapture '30-acrylic')
& $probe $dll 'border0'
Start-Sleep -Milliseconds 900
[void](Save-ScreenCapture '31-noline')
& $probe $dll 'default'
Start-Sleep -Milliseconds 900
[void](Save-ScreenCapture '32-default')
Write-Host '--- restart explorer ---'
$old = @((Get-Process explorer).Id)
Stop-Process -Id $old -Force
$sw = [Diagnostics.Stopwatch]::StartNew()
$newPid = 0
while ($sw.Elapsed.TotalSeconds -lt 15) {
    Start-Sleep -Milliseconds 300
    foreach ($candidate in @(Get-Process explorer -ErrorAction SilentlyContinue)) {
        if ($old -notcontains $candidate.Id) { $newPid = $candidate.Id; break }
    }
    if ($newPid -ne 0) { break }
}
Write-Host ("old=" + ($old -join ',') + " new=$newPid elapsed=" + [math]::Round($sw.Elapsed.TotalSeconds, 1) + 's')
if ($newPid -eq 0) { throw 'explorer did not come back within 15 seconds.' }
Start-Sleep -Milliseconds 1500
[void](Save-ScreenCapture '40-after-explorer-restart')
$m = (Get-Process explorer).Modules | Where-Object { $_.ModuleName -like '*ExplorerTAP*' }
Write-Host ("tap_module_after_restart=" + $(if ($m) { ($m.ModuleName -join ',') } else { 'absent' }))
& $probe $dll 'clear' '00000000'
Start-Sleep -Milliseconds 1200
[void](Save-ScreenCapture '41-reinject')
Write-Host ("reinject_exit=$LASTEXITCODE")
