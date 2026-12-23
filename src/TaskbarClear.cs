using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

internal static class Program
{
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern IntPtr FindWindow(string cls, string title);
    [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint pid);
    [DllImport("user32.dll")] private static extern bool EnumChildWindows(IntPtr parent, EnumProc cb, IntPtr l);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern int GetClassName(IntPtr hWnd, StringBuilder name, int max);
    private delegate bool EnumProc(IntPtr hWnd, IntPtr lParam);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] private static extern IntPtr LoadLibraryW(string path);
    [DllImport("kernel32.dll", CharSet = CharSet.Ansi, SetLastError = true)] private static extern IntPtr GetProcAddress(IntPtr h, string name);
    [DllImport("ole32.dll")] private static extern int CoInitializeEx(IntPtr p, uint flags);

    [UnmanagedFunctionPointer(CallingConvention.Winapi)]
    private delegate int InjectFn(IntPtr hwnd, ref Guid iid, out IntPtr ppv);
    [UnmanagedFunctionPointer(CallingConvention.Winapi)]
    private delegate int SetAppFn(IntPtr self, IntPtr hwnd, int brush, uint color);
    [UnmanagedFunctionPointer(CallingConvention.Winapi)]
    private delegate int SetBlurFn(IntPtr self, IntPtr hwnd, uint color, float amount);
    [UnmanagedFunctionPointer(CallingConvention.Winapi)]
    private delegate int OneHwndFn(IntPtr self, IntPtr hwnd);
    [UnmanagedFunctionPointer(CallingConvention.Winapi)]
    private delegate int BorderFn(IntPtr self, IntPtr hwnd, int visible);

    private static readonly Guid IID_ITaskbarAppearanceService = new Guid("5bcf9150-c28a-4ef2-913c-4c3ea2f5ead0");
    private static string s_LogPath;
    private static readonly object s_LogLock = new object();

    private static void Log(string fmt, params object[] args)
    {
        string line = DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss.fff") + "  " + string.Format(fmt, args);
        if (s_LogPath != null)
        {
            try { lock (s_LogLock) { File.AppendAllText(s_LogPath, line + Environment.NewLine, Encoding.UTF8); } } catch { }
        }
    }

    private static uint[] ExplorerPids()
    {
        List<uint> list = new List<uint>();
        foreach (Process p in Process.GetProcessesByName("explorer")) list.Add((uint)p.Id);
        return list.ToArray();
    }

    private static uint RestartExplorer()
    {
        List<uint> old = new List<uint>(ExplorerPids());
        foreach (Process p in Process.GetProcessesByName("explorer"))
        {
            try { p.Kill(); Log("killed explorer pid={0}", p.Id); } catch (Exception ex) { Log("kill failed: {0}", ex.Message); }
        }
        bool started = false;
        Stopwatch sw = Stopwatch.StartNew();
        while (sw.Elapsed.TotalSeconds < 20)
        {
            Thread.Sleep(200);
            foreach (uint pid in ExplorerPids())
            {
                if (!old.Contains(pid)) { Log("new explorer pid={0}", pid); return pid; }
            }
            if (!started && sw.Elapsed.TotalSeconds > 4)
            {
                started = true;
                try { Process.Start("explorer.exe"); Log("started explorer.exe manually"); }
                catch (Exception ex) { Log("start explorer failed: {0}", ex.Message); }
            }
        }
        return 0;
    }

    private static IntPtr WaitForTray(uint pid, int seconds)
    {
        Stopwatch sw = Stopwatch.StartNew();
        while (sw.Elapsed.TotalSeconds < seconds)
        {
            IntPtr tray = FindWindow("Shell_TrayWnd", null);
            if (tray != IntPtr.Zero)
            {
                if (pid == 0) return tray;
                uint owner;
                GetWindowThreadProcessId(tray, out owner);
                if (owner == pid) { Thread.Sleep(600); return tray; }
            }
            Thread.Sleep(200);
        }
        return IntPtr.Zero;
    }

    private static bool HasXamlIsland(IntPtr tray)
    {
        bool found = false;
        EnumChildWindows(tray, delegate (IntPtr h, IntPtr l)
        {
            StringBuilder sb = new StringBuilder(256);
            GetClassName(h, sb, 256);
            if (sb.ToString() == "Windows.UI.Composition.DesktopWindowContentBridge") { found = true; return false; }
            return true;
        }, IntPtr.Zero);
        return found;
    }

    private static IntPtr WaitForXamlIsland(uint pid, int seconds)
    {
        Stopwatch sw = Stopwatch.StartNew();
        while (sw.Elapsed.TotalSeconds < seconds)
        {
            IntPtr tray = FindWindow("Shell_TrayWnd", null);
            if (tray != IntPtr.Zero)
            {
                uint owner;
                GetWindowThreadProcessId(tray, out owner);
                if ((pid == 0 || owner == pid) && HasXamlIsland(tray))
                {
                    Log("XAML island ready after {0}ms", sw.ElapsedMilliseconds);
                    Thread.Sleep(500);
                    return tray;
                }
            }
            Thread.Sleep(100);
        }
        Log("XAML island not seen within {0}s", seconds);
        return IntPtr.Zero;
    }

    private static int ApplyBorder(IntPtr svc, IntPtr tray, bool visible)
    {
        IntPtr vtbl = Marshal.ReadIntPtr(svc);
        BorderFn fn = (BorderFn)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(vtbl, 6 * IntPtr.Size), typeof(BorderFn));
        return fn(svc, tray, visible ? 1 : 0);
    }

    private static bool IsKnownMode(string mode)
    {
        return mode == "clear" || mode == "acrylic" || mode == "blur" || mode == "default"
            || mode == "border0" || mode == "border1" || mode == "restart";
    }

    private static bool TryParseColor(string text, out uint color)
    {
        color = 0u;
        if (string.IsNullOrEmpty(text)) return false;
        string hex = text;
        if (hex.StartsWith("0x", StringComparison.OrdinalIgnoreCase)) hex = hex.Substring(2);
        if (hex.Length != 8) return false;
        return uint.TryParse(hex, NumberStyles.HexNumber, CultureInfo.InvariantCulture, out color);
    }

    private static int Main(string[] args)
    {
        string exeDir = Path.GetDirectoryName(System.Reflection.Assembly.GetExecutingAssembly().Location);
        s_LogPath = Path.Combine(exeDir, "TaskbarClear.log");

        // Validate the whole command line before touching explorer or loading native code.
        string mode = args.Length > 0 ? args[0].ToLowerInvariant() : "clear";
        if (!IsKnownMode(mode)) { Log("unknown mode {0}", mode); return 2; }

        bool once = false, noline = false, colorSet = false;
        uint color = 0u;
        string dll = null;
        for (int i = 1; i < args.Length; i++)
        {
            string a = args[i];
            if (a == "--once") { once = true; continue; }
            if (a == "--noline") { noline = true; continue; }
            if (a == "--dll")
            {
                if (i + 1 >= args.Length) { Log("missing path after --dll"); return 2; }
                dll = args[++i];
                continue;
            }
            if (a.StartsWith("--")) { Log("unknown option {0}", a); return 2; }
            if (colorSet) { Log("unexpected argument {0}", a); return 2; }
            uint parsed;
            if (!TryParseColor(a, out parsed))
            {
                Log("invalid color {0} (expected 8 hex digits, AABBGGRR)", a);
                return 2;
            }
            color = parsed;
            colorSet = true;
        }
        if (!colorSet) color = (mode == "acrylic" || mode == "blur") ? 0x99202020u : 0x00000000u;

        if (dll == null)
        {
            dll = Path.Combine(exeDir, "ExplorerTAP.dll");
        }
        else
        {
            try { dll = Path.GetFullPath(dll); }
            catch (Exception ex) { Log("invalid DLL path: {0}", ex.Message); return 3; }
        }
        Log("start mode={0} color=0x{1:X8} once={2} noline={3} dll={4}", mode, color, once, noline, dll);
        if (!File.Exists(dll)) { Log("DLL not found: {0}", dll); return 3; }

        int hr = CoInitializeEx(IntPtr.Zero, 0x2);
        if (hr < 0 && hr != unchecked((int)0x80010106)) { Log("CoInitializeEx failed 0x{0:X8}", hr); return 2; }

        uint targetPid = 0;
        if (mode == "restart")
        {
            targetPid = RestartExplorer();
            if (targetPid == 0) { Log("restart explorer failed"); return 7; }
        }

        IntPtr tray = WaitForTray(targetPid, 30);
        if (tray == IntPtr.Zero) { Log("Shell_TrayWnd not found"); return 5; }
        Log("Shell_TrayWnd=0x{0:X}", tray.ToInt64());

        if (mode != "restart" && !HasXamlIsland(tray))
        {
            // Likely right after logon or an explorer restart: wait for the XAML taskbar
            // to come up instead of burning the 30s TAP retry inside ExplorerTAP.
            Log("XAML island not present yet, waiting up to 30s");
            IntPtr island = WaitForXamlIsland(0, 30);
            if (island != IntPtr.Zero) tray = island;
        }

        if (mode == "restart")
        {
            // A freshly started explorer cannot host XAML diagnostics yet: injecting right
            // after the tray window appears fails (TAPSite retries for 30s and gives up).
            // Wait until the XAML island of the taskbar exists, then give it a moment.
            IntPtr island = WaitForXamlIsland(targetPid, 30);
            if (island == IntPtr.Zero) { Log("warning: XAML island not detected, trying anyway"); }
            else tray = island;
            tray = WaitForTray(targetPid, 15);
            if (tray == IntPtr.Zero) { Log("Shell_TrayWnd gone after settle"); return 5; }
            Log("Shell_TrayWnd=0x{0:X}", tray.ToInt64());
        }

        IntPtr mod = LoadLibraryW(dll);
        if (mod == IntPtr.Zero) { Log("LoadLibrary failed err={0}", Marshal.GetLastWin32Error()); return 3; }
        IntPtr proc = GetProcAddress(mod, "InjectExplorerTAP");
        if (proc == IntPtr.Zero) { Log("GetProcAddress failed err={0}", Marshal.GetLastWin32Error()); return 4; }
        InjectFn inject = (InjectFn)Marshal.GetDelegateForFunctionPointer(proc, typeof(InjectFn));

        IntPtr svc = IntPtr.Zero;
        Guid iid = IID_ITaskbarAppearanceService;
        const int maxAttempts = 3;
        for (int attempt = 1; attempt <= maxAttempts; attempt++)
        {
            Stopwatch isw = Stopwatch.StartNew();
            hr = inject(tray, ref iid, out svc);
            isw.Stop();
            Log("InjectExplorerTAP hr=0x{0:X8} svc=0x{1:X} attempt={2} took={3}ms", hr, svc.ToInt64(), attempt, isw.ElapsedMilliseconds);
            if (hr >= 0 && svc != IntPtr.Zero) break;
            if (attempt < maxAttempts)
            {
                Log("inject failed, retrying in 5s");
                Thread.Sleep(5000);
                IntPtr t2 = WaitForTray(targetPid, 15);
                if (t2 == IntPtr.Zero) { Log("taskbar disappeared before retry"); return 5; }
                tray = t2;
            }
        }
        if (hr < 0 || svc == IntPtr.Zero) return 6;

        IntPtr vtbl = Marshal.ReadIntPtr(svc);
        Func<int> apply;
        switch (mode)
        {
            case "clear":
            case "restart":
            {
                SetAppFn fn = (SetAppFn)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(vtbl, 3 * IntPtr.Size), typeof(SetAppFn));
                apply = delegate { return fn(svc, tray, 1, color); };
                break;
            }
            case "acrylic":
            {
                SetAppFn fn = (SetAppFn)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(vtbl, 3 * IntPtr.Size), typeof(SetAppFn));
                apply = delegate { return fn(svc, tray, 0, color); };
                break;
            }
            case "blur":
            {
                SetBlurFn fn = (SetBlurFn)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(vtbl, 4 * IntPtr.Size), typeof(SetBlurFn));
                apply = delegate { return fn(svc, tray, color, 20.0f); };
                break;
            }
            case "default":
            {
                OneHwndFn fn = (OneHwndFn)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(vtbl, 5 * IntPtr.Size), typeof(OneHwndFn));
                apply = delegate { return fn(svc, tray); };
                break;
            }
            case "border0":
            case "border1":
            {
                BorderFn fn = (BorderFn)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(vtbl, 6 * IntPtr.Size), typeof(BorderFn));
                int vis = mode == "border0" ? 0 : 1;
                apply = delegate { return fn(svc, tray, vis); };
                break;
            }
            default:
                Log("unknown mode {0}", mode);
                return 2;
        }

        int res = apply();
        Log("{0} first hr=0x{1:X8}", mode, res);
        if (noline) Log("border0 hr=0x{0:X8}", ApplyBorder(svc, tray, false));
        if (!once && mode != "default" && mode != "border0" && mode != "border1")
        {
            Thread.Sleep(1200);
            int res2 = apply();
            Log("{0} retry hr=0x{1:X8}", mode, res2);
            if (noline) Log("border0 hr=0x{0:X8}", ApplyBorder(svc, tray, false));
        }
        Log("done exit={0}", res < 0 ? 8 : 0);
        return res < 0 ? 8 : 0;
    }
}
