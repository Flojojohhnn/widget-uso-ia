using System;
using System.Runtime.InteropServices;
using System.Text;

namespace UsoIA.UI
{
    static class Win32
    {
        [StructLayout(LayoutKind.Sequential)]
        public struct Rect
        {
            public int L, T, R, B;
            public int Ancho { get { return R - L; } }
            public int Alto { get { return B - T; } }
        }
        [StructLayout(LayoutKind.Sequential)] public struct Punto { public int X, Y; }

        public delegate void EventoWin(IntPtr hook, uint ev, IntPtr h, int obj, int hijo, uint hilo, uint ms);

        [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindow(string clase, string titulo);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindowEx(IntPtr padre, IntPtr despues, string clase, string titulo);
        [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out Rect r);
        [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr tras, int x, int y, int w, int a, uint f);
        [DllImport("user32.dll")] public static extern bool GetCursorPos(out Punto p);
        [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
        [DllImport("user32.dll", EntryPoint = "GetWindowLong")] static extern int GetWindowLong(IntPtr h, int i);
        [DllImport("user32.dll", EntryPoint = "SetWindowLong")] static extern int SetWindowLong(IntPtr h, int i, int v);
        [DllImport("user32.dll")] public static extern IntPtr SetWinEventHook(uint a, uint b, IntPtr m, EventoWin f, uint p, uint t, uint fl);
        [DllImport("user32.dll")] public static extern bool UnhookWinEvent(IntPtr h);
        [DllImport("user32.dll")] public static extern bool DestroyIcon(IntPtr h);
        [DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(IntPtr h, int a, ref int v, int n);

        public static readonly IntPtr Arriba = new IntPtr(-1), NoArriba = new IntPtr(-2);
        public const uint SinTamano = 1, SinMover = 2, SinOrden = 4, SinActivar = 0x10;

        public static void NoRobarFoco(IntPtr h)
        {
            const int EX = -20, HERRAMIENTA = 0x80, NOACTIVAR = 0x08000000;
            SetWindowLong(h, EX, GetWindowLong(h, EX) | HERRAMIENTA | NOACTIVAR);
        }

        public static string Clase(IntPtr h)
        {
            var s = new StringBuilder(128);
            GetClassName(h, s, 128);
            return s.ToString();
        }

        /// <summary>Hay un juego, un video o una presentación ocupando toda la pantalla donde está el punto dado.</summary>
        public static bool PantallaCompleta(System.Windows.Forms.Screen p)
        {
            var h = GetForegroundWindow(); Rect r;
            if (h == IntPtr.Zero || !GetWindowRect(h, out r)) return false;
            var b = p.Bounds;
            if (r.L > b.Left || r.T > b.Top || r.R < b.Right || r.B < b.Bottom) return false;
            var c = Clase(h);
            return c != "Progman" && c != "WorkerW" && !c.StartsWith("Shell_") && c != "Windows.UI.Core.CoreWindow"
                && c != "XamlExplorerHostIslandWindow" && c != "ForegroundStaging" && c != "MultitaskingViewFrame";
        }
    }
}
