#Requires -Version 5.1
# Removes the per-user logon task (if present). Does not change the current appearance.
$ErrorActionPreference = 'Stop'
$task = Get-ScheduledTask -TaskName 'TaskbarClear' -ErrorAction SilentlyContinue
if ($null -eq $task) {
    Write-Host "No scheduled task named 'TaskbarClear' is installed. Nothing to remove."
    exit 0
}

try {
    Unregister-ScheduledTask -TaskName 'TaskbarClear' -Confirm:$false -ErrorAction Stop
} catch {
    [Console]::Error.WriteLine("Failed to remove the scheduled task: $($_.Exception.Message)")
    exit 1
}

Write-Host "OK: scheduled task 'TaskbarClear' removed. The current taskbar appearance was not changed."
