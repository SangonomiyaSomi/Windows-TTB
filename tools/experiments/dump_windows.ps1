Add-Type @"
using System;
using System.Text;
using System.Runtime.InteropServices;
using System.Collections.Generic;
public class E {
 public delegate bool EnumProc(IntPtr h, IntPtr l);
 [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr FindWindow(string c, string n);
 [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr p, EnumProc cb, IntPtr l);
 [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
 [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
 [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
 public static List<string> Dump(IntPtr root){
  var list = new List<string>(); uint pid=0; GetWindowThreadProcessId(root, out pid);
  list.Add("ROOT pid=" + pid + " hwnd=" + root.ToInt64().ToString("X"));
  EnumChildWindows(root, (h,l) => {
    var sb=new StringBuilder(256); GetClassName(h, sb, 256);
    var tb=new StringBuilder(256); GetWindowText(h, tb, 256);
    uint p=0; GetWindowThreadProcessId(h, out p);
    list.Add(sb.ToString() + " | title=" + tb.ToString() + " | hwnd=" + h.ToInt64().ToString("X") + " pid=" + p);
    return true;
  }, IntPtr.Zero);
  return list;
 }
}
"@
$tray=[E]::FindWindow("Shell_TrayWnd",$null)
[E]::Dump($tray) | Select-Object -First 30