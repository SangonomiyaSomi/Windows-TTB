using System;
using System.Runtime.InteropServices;

internal static class Program
{
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern IntPtr FindWindow(string cls, string title);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] private static extern IntPtr LoadLibraryW(string path);
    [DllImport("kernel32.dll", CharSet = CharSet.Ansi)] private static extern IntPtr GetProcAddress(IntPtr h, string name);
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

    private static int Main(string[] args)
    {
        if (args.Length < 2)
        {
            Console.Error.WriteLine("usage: TAPOneShot <ExplorerTAP.dll> <clear|acrylic|blur|default|border0|border1> [color hex]");
            return 2;
        }
        string dllPath = args[0];
        string mode = args[1];
        uint color = args.Length > 2 ? Convert.ToUInt32(args[2], 16) : 0u;

        int hr = CoInitializeEx(IntPtr.Zero, 0x2);
        Console.WriteLine("CoInitializeEx hr=0x{0:X8}", hr);

        IntPtr mod = LoadLibraryW(dllPath);
        if (mod == IntPtr.Zero) { Console.WriteLine("LoadLibrary failed err={0}", Marshal.GetLastWin32Error()); return 3; }
        IntPtr proc = GetProcAddress(mod, "InjectExplorerTAP");
        if (proc == IntPtr.Zero) { Console.WriteLine("GetProcAddress failed err={0}", Marshal.GetLastWin32Error()); return 4; }
        InjectFn inject = (InjectFn)Marshal.GetDelegateForFunctionPointer(proc, typeof(InjectFn));

        IntPtr tray = FindWindow("Shell_TrayWnd", null);
        Console.WriteLine("Shell_TrayWnd=0x{0:X}", tray.ToInt64());
        if (tray == IntPtr.Zero) return 5;

        IntPtr svc = IntPtr.Zero;
        Guid iid = IID_ITaskbarAppearanceService;
        hr = inject(tray, ref iid, out svc);
        Console.WriteLine("InjectExplorerTAP hr=0x{0:X8} svc=0x{1:X}", hr, svc.ToInt64());
        if (hr < 0 || svc == IntPtr.Zero) return 6;

        IntPtr vtbl = Marshal.ReadIntPtr(svc);
        Console.WriteLine("vtable=0x{0:X}", vtbl.ToInt64());
        int res;
        if (mode == "clear")
        {
            SetAppFn fn = (SetAppFn)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(vtbl, 3 * IntPtr.Size), typeof(SetAppFn));
            res = fn(svc, tray, 1, color); // TaskbarBrush.SolidColor = 1
            Console.WriteLine("SetTaskbarAppearance(SolidColor, 0x{0:X8}) hr=0x{1:X8}", color, res);
        }
        else if (mode == "acrylic")
        {
            SetAppFn fn = (SetAppFn)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(vtbl, 3 * IntPtr.Size), typeof(SetAppFn));
            res = fn(svc, tray, 0, color); // TaskbarBrush.Acrylic = 0
            Console.WriteLine("SetTaskbarAppearance(Acrylic, 0x{0:X8}) hr=0x{1:X8}", color, res);
        }
        else if (mode == "blur")
        {
            SetBlurFn fn = (SetBlurFn)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(vtbl, 4 * IntPtr.Size), typeof(SetBlurFn));
            res = fn(svc, tray, color, 10.0f);
            Console.WriteLine("SetTaskbarBlur(0x{0:X8},10) hr=0x{1:X8}", color, res);
        }
        else if (mode == "default")
        {
            OneHwndFn fn = (OneHwndFn)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(vtbl, 5 * IntPtr.Size), typeof(OneHwndFn));
            res = fn(svc, tray);
            Console.WriteLine("ReturnTaskbarToDefaultAppearance hr=0x{0:X8}", res);
        }
        else if (mode == "border0" || mode == "border1")
        {
            BorderFn fn = (BorderFn)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(vtbl, 6 * IntPtr.Size), typeof(BorderFn));
            int vis = mode == "border1" ? 1 : 0;
            res = fn(svc, tray, vis);
            Console.WriteLine("SetTaskbarBorderVisibility({0}) hr=0x{1:X8}", vis, res);
        }
        else
        {
            Console.WriteLine("unknown mode " + mode);
            return 7;
        }
        return res < 0 ? 8 : 0;
    }
}
