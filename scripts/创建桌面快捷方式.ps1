#Requires -Version 5.1
# Creates a desktop shortcut that restarts explorer and re-applies the transparent taskbar.
# No administrator rights are required. Delete the shortcut manually to undo.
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
    $desktop = [Environment]::GetFolderPath('Desktop')
    $lnkPath = Join-Path $desktop '重启资源管理器（恢复透明任务栏）.lnk'
    $shell = New-Object -ComObject WScript.Shell
    $lnk = $shell.CreateShortcut($lnkPath)
    $lnk.TargetPath = $exe
    $lnk.Arguments = 'restart 00000000 --noline'
    $lnk.WorkingDirectory = Split-Path -Parent $exe
    $lnk.Description = 'Restart explorer.exe and re-apply the transparent taskbar (about 14 seconds).'
    $lnk.Save()
} catch {
    [Console]::Error.WriteLine("Failed to create the desktop shortcut: $($_.Exception.Message)")
    exit 1
}

Write-Host "OK: $lnkPath"
