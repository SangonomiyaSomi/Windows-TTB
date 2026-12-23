#Requires -Version 5.1
# Creates a per-user scheduled task: apply a fully transparent taskbar 10 s after logon.
# No administrator rights are required. Remove it with 卸载-登录自启.ps1.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$exe  = Join-Path $root 'bin\TaskbarClear.exe'
$dll  = Join-Path $root 'bin\ExplorerTAP.dll'
foreach ($required in @($exe, $dll)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
        [Console]::Error.WriteLine("Required runtime file not found: $required")
        exit 1
    }
}

try {
    $who     = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
    $action  = New-ScheduledTaskAction -Execute $exe -Argument 'clear 00000000 --noline'
    $trigger = New-ScheduledTaskTrigger -AtLogOn -User $who
    $trigger.Delay = 'PT10S'
    $settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 1) -MultipleInstances IgnoreNew
    Register-ScheduledTask -TaskName 'TaskbarClear' -Action $action -Trigger $trigger -Settings $settings -User $who -Description 'Apply a fully transparent taskbar at logon (TaskbarClear).' -Force | Out-Null
} catch {
    [Console]::Error.WriteLine("Failed to register the scheduled task: $($_.Exception.Message)")
    exit 1
}

Write-Host "OK: scheduled task 'TaskbarClear' created (at logon, delay 10 s; waits for the XAML taskbar if needed)."
Write-Host "Executable: $exe"
