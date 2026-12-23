#Requires -Version 5.1
# Experiment: apply SetWindowCompositionAttribute to the Win11 taskbar and capture the result.
# This temporarily changes window composition attributes. Captures go to artifacts/experiments/.
param([switch]$Force)
. (Join-Path $PSScriptRoot 'common.ps1')
if (-not $Force) {
    Write-Host 'Refused: this probe changes taskbar composition attributes. Re-run with -Force to confirm.'
    exit 2
}
$ErrorActionPreference = 'Stop'
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class Swca {
  [StructLayout(LayoutKind.Sequential)] public struct ACCENT_POLICY { public int AccentState; public int AccentFlags; public uint GradientColor; public int AnimationId; }
  [StructLayout(LayoutKind.Sequential)] public struct WINDOWCOMPOSITIONATTRIBDATA { public int Attrib; public IntPtr pvData; public uint cbData; }
  [DllImport("user32.dll")] public static extern bool SetWindowCompositionAttribute(IntPtr hwnd, ref WINDOWCOMPOSITIONATTRIBDATA data);
  [DllImport("user32.dll")] public static extern IntPtr FindWindow(string cls, string title);
  [DllImport("user32.dll")] public static extern IntPtr FindWindowEx(IntPtr parent, IntPtr after, string cls, string title);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr SendMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
  public static bool Apply(IntPtr h, int state, uint color, int flags) {
     ACCENT_POLICY p = new ACCENT_POLICY { AccentState = state, AccentFlags = flags, GradientColor = color, AnimationId = 0 };
     IntPtr mem = Marshal.AllocHGlobal(Marshal.SizeOf(p));
     WINDOWCOMPOSITIONATTRIBDATA d = new WINDOWCOMPOSITIONATTRIBDATA { Attrib = 0x13, pvData = mem, cbData = (uint)Marshal.SizeOf(p) };
     try { Marshal.StructureToPtr(p, mem, false); return SetWindowCompositionAttribute(h, ref d); } finally { Marshal.FreeHGlobal(mem); }
  }
}
'@
function Shot([string]$Name) {
    $path = Save-ScreenCapture $Name
    Write-Host "saved $path"
}
$tray = [Swca]::FindWindow('Shell_TrayWnd', $null)
$bridge = [Swca]::FindWindowEx($tray, [IntPtr]::Zero, 'Windows.UI.Composition.DesktopWindowContentBridge', $null)
Write-Host "tray=$tray bridge=$bridge"
Shot '00-baseline'
Write-Host ("tray state=2 a=0 -> " + [Swca]::Apply($tray, 2, 0x00000000, 2))
Start-Sleep -Milliseconds 500; Shot '01-tray-s2'
Write-Host ("tray state=3 a=0 -> " + [Swca]::Apply($tray, 3, 0x00000000, 2))
Start-Sleep -Milliseconds 500; Shot '02-tray-s3'
Write-Host ("bridge state=2 a=0 -> " + [Swca]::Apply($bridge, 2, 0x00000000, 2))
Start-Sleep -Milliseconds 500; Shot '03-bridge-s2'
Write-Host ("bridge state=3 a=0 -> " + [Swca]::Apply($bridge, 3, 0x00000000, 2))
Start-Sleep -Milliseconds 500; Shot '04-bridge-s3'
# Restore attempt, as in the original experiment.
Write-Host ("restore tray msg -> " + [Swca]::SendMessage($tray, 0x031E, [IntPtr]1, [IntPtr]0))
Write-Host ("restore bridge msg -> " + [Swca]::SendMessage($bridge, 0x031E, [IntPtr]1, [IntPtr]0))
Start-Sleep -Milliseconds 800; Shot '05-restored'
