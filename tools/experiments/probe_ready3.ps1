#Requires -Version 5.1
# DESTRUCTIVE experiment: force-restarts explorer and polls descendant window classes for
# DesktopWindowContentBridge before invoking TaskbarClear once. This is the logic later
# adopted by TaskbarClear's readiness wait. Open File Explorer windows will be closed.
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
using System.Text;
using System.Runtime.InteropServices;
public class E3 {
 public delegate bool EnumProc(IntPtr h, IntPtr l);
 [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr FindWindow(string c, string n);
 [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr p, EnumProc cb, IntPtr l);
 [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
 [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
 public static bool HasBridge(IntPtr root){
  bool found=false;
  EnumChildWindows(root, (h,l) => { var sb=new StringBuilder(256); GetClassName(h, sb, 256); if(sb.ToString()=="Windows.UI.Composition.DesktopWindowContentBridge"){ found=true; return false; } return true; }, IntPtr.Zero);
  return found;
 }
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
$tray = [IntPtr]::Zero; $trayT = -1; $bridgeT = -1
while ($sw.ElapsedMilliseconds -lt 20000) {
    if ($tray -eq [IntPtr]::Zero) {
        $h = [E3]::FindWindow('Shell_TrayWnd', $null)
        if ($h -ne [IntPtr]::Zero) { $q = 0; [void][E3]::GetWindowThreadProcessId($h, [ref]$q); if ($q -eq $pid0) { $tray = $h; $trayT = $sw.ElapsedMilliseconds } }
    }
    if ($tray -ne [IntPtr]::Zero -and $bridgeT -lt 0) { if ([E3]::HasBridge($tray)) { $bridgeT = $sw.ElapsedMilliseconds; break } }
    Start-Sleep -Milliseconds 50
}
Write-Host ("pid=$pid0 tray=" + $trayT + "ms bridge=" + $bridgeT + "ms")
$sw2 = [Diagnostics.Stopwatch]::StartNew()
$rr = Start-Process -FilePath $script:TaskbarClear -ArgumentList 'clear', '00000000', '--once' -Wait -PassThru
$sw2.Stop()
Write-Host ("inject exit=" + $rr.ExitCode + " elapsed=" + $sw2.ElapsedMilliseconds + "ms")
