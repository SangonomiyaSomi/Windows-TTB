#Requires -Version 5.1
# DESTRUCTIVE experiment: like probe_ready.ps1, but also waits for the XAML taskbar modules
# before invoking TaskbarClear. Open File Explorer windows will be closed.
param([switch]$Force)
. (Join-Path $PSScriptRoot 'common.ps1')
if (-not $Force) {
    Write-Host 'Refused: this probe force-restarts explorer. Re-run with -Force to confirm.'
    exit 2
}
Assert-TaskbarRuntime
$ErrorActionPreference = 'Stop'
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class W {
 [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr FindWindow(string c, string n);
 [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr FindWindowEx(IntPtr p, IntPtr a, string c, string n);
 [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
}
"@

$old = @(Get-Process explorer | ForEach-Object { $_.Id })
Write-Host ("old=" + ($old -join ','))
Stop-Process -Name explorer -Force
$pid0 = 0
while ($pid0 -eq 0) {
    Start-Sleep -Milliseconds 50
    foreach ($q in @(Get-Process explorer -ErrorAction SilentlyContinue)) { if ($old -notcontains $q.Id) { $pid0 = $q.Id } }
}
$sw = [Diagnostics.Stopwatch]::StartNew()
$tray = [IntPtr]::Zero; $trayT = -1; $bridgeT = -1; $modXamlT = -1; $modViewT = -1
while ($sw.ElapsedMilliseconds -lt 20000) {
    if ($tray -eq [IntPtr]::Zero) {
        $h = [W]::FindWindow('Shell_TrayWnd', $null)
        if ($h -ne [IntPtr]::Zero) { $q = 0; [void][W]::GetWindowThreadProcessId($h, [ref]$q); if ($q -eq $pid0) { $tray = $h; $trayT = $sw.ElapsedMilliseconds } }
    }
    if ($tray -ne [IntPtr]::Zero -and $bridgeT -lt 0) {
        $b = [W]::FindWindowEx($tray, [IntPtr]::Zero, 'Windows.UI.Composition.DesktopWindowContentBridge', $null)
        if ($b -ne [IntPtr]::Zero) { $bridgeT = $sw.ElapsedMilliseconds }
    }
    if ($modXamlT -lt 0 -or $modViewT -lt 0) {
        try { $mods = [System.Diagnostics.Process]::GetProcessById($pid0).Modules } catch { $mods = $null }
        if ($mods) {
            if ($modXamlT -lt 0 -and ($mods | Where-Object { $_.ModuleName -eq 'Windows.UI.Xaml.dll' })) { $modXamlT = $sw.ElapsedMilliseconds }
            if ($modViewT -lt 0 -and ($mods | Where-Object { $_.ModuleName -eq 'Taskbar.View.dll' })) { $modViewT = $sw.ElapsedMilliseconds }
        }
    }
    if ($tray -ne [IntPtr]::Zero -and $bridgeT -ge 0 -and $modXamlT -ge 0 -and $modViewT -ge 0) { break }
    Start-Sleep -Milliseconds 100
}
Write-Host ("pid=$pid0 tray=" + $trayT + "ms bridge=" + $bridgeT + "ms xamlMod=" + $modXamlT + "ms viewMod=" + $modViewT + "ms")
$sw2 = [Diagnostics.Stopwatch]::StartNew()
$rr = Start-Process -FilePath $script:TaskbarClear -ArgumentList 'clear', '00000000', '--once' -Wait -PassThru
$sw2.Stop()
Write-Host ("inject at ready exit=" + $rr.ExitCode + " elapsed=" + $sw2.ElapsedMilliseconds + "ms")
