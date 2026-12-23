#Requires -Version 5.1
# DESTRUCTIVE experiment: force-restarts explorer, waits for the XAML taskbar bridge,
# then runs TaskbarClear once. Open File Explorer windows will be closed.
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

$old = @((Get-Process explorer).Id)
Write-Host ("old=" + ($old -join ','))
Stop-Process -Name explorer -Force
while (-not ($p = Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Sleep -Milliseconds 100 }
$pid0 = ($p | Select-Object -First 1).Id
$sw = [Diagnostics.Stopwatch]::StartNew()
$tray = [IntPtr]::Zero; $trayT = -1; $bridgeT = -1
while ($sw.ElapsedMilliseconds -lt 20000) {
    if ($tray -eq [IntPtr]::Zero) {
        $h = [W]::FindWindow('Shell_TrayWnd', $null)
        if ($h -ne [IntPtr]::Zero) { $q = 0; [void][W]::GetWindowThreadProcessId($h, [ref]$q); if ($q -eq $pid0) { $tray = $h; $trayT = $sw.ElapsedMilliseconds } }
    }
    if ($tray -ne [IntPtr]::Zero -and $bridgeT -eq 0) {
        $b = [W]::FindWindowEx($tray, [IntPtr]::Zero, 'Windows.UI.Composition.DesktopWindowContentBridge', $null)
        if ($b -ne [IntPtr]::Zero) { $bridgeT = $sw.ElapsedMilliseconds; break }
    }
    Start-Sleep -Milliseconds 100
}
Write-Host ("pid=$pid0 tray=" + $trayT + "ms bridge=" + $bridgeT + "ms")
$sw2 = [Diagnostics.Stopwatch]::StartNew()
$rr = Start-Process -FilePath $script:TaskbarClear -ArgumentList 'clear', '00000000', '--once' -Wait -PassThru
$sw2.Stop()
Write-Host ("inject exit=" + $rr.ExitCode + " elapsed=" + $sw2.ElapsedMilliseconds + "ms")
