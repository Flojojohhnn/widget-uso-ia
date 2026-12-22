using System;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Threading;
using Microsoft.Win32;
using UsoIA.Core;
using WF = System.Windows.Forms;

namespace UsoIA.UI
{
    /// <summary>El widget: tarjeta flotante o tira apoyada sobre la barra de tareas.</summary>
    sealed class Ventana : Window
    {
        readonly Motor motor;
        readonly Action ajustes, menu;
        readonly Border marco = new Border { SnapsToDevicePixels = true };
        readonly DispatcherTimer vigia = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(700) };
        readonly Win32.EventoWin alCambiarFoco;
        IntPtr h, gancho;
        bool arrastrando;
        /// <summary>El usuario lo quiere visible (distinto de que ahora esté tapado por pantalla completa).</summary>
        public bool Querida { get; private set; }

        public Ventana(Motor m, Action abrirAjustes, Action abrirMenu)
        {
            motor = m; ajustes = abrirAjustes; menu = abrirMenu;
            Title = "Uso IA"; WindowStyle = WindowStyle.None; AllowsTransparency = true; Background = Brushes.Transparent;
            ShowInTaskbar = false; ShowActivated = false; ResizeMode = ResizeMode.NoResize; SizeToContent = SizeToContent.WidthAndHeight;
            FontFamily = new FontFamily("Segoe UI Variable Text, Segoe UI"); UseLayoutRounding = true;
            WindowStartupLocation = WindowStartupLocation.Manual; Left = -10000; Top = 0;
            TextOptions.SetTextFormattingMode(this, TextFormattingMode.Display);
            Content = marco;
            SourceInitialized += (s, e) => { h = new WindowInteropHelper(this).Handle; Win32.NoRobarFoco(h); Ubicar(); };
            SizeChanged += (s, e) => Dispatcher.BeginInvoke(new Action(Ubicar), DispatcherPriority.Loaded);
            motor.Cambio += Dibujar;
            SystemEvents.DisplaySettingsChanged += (s, e) => Dispatcher.BeginInvoke(new Action(Ubicar));
            MouseRightButtonUp += (s, e) => { e.Handled = true; menu(); };
            MouseLeftButtonDown += Tomar;
            alCambiarFoco = (a, b, c, d, f, g, i) => Vigilar();
            gancho = Win32.SetWinEventHook(3, 3, IntPtr.Zero, alCambiarFoco, 0, 0, 0);
            vigia.Tick += (s, e) => Vigilar();
            Closed += (s, e) => { vigia.Stop(); if (gancho != IntPtr.Zero) Win32.UnhookWinEvent(gancho); };
            Aplicar();
        }

        public void Mostrar(bool si)
        {
            Querida = si;
            if (si) { Show(); vigia.Start(); Vigilar(); Ubicar(); } else { vigia.Stop(); Hide(); }
        }

        /// <summary>Vuelve a aplicar las preferencias.</summary>
        public void Aplicar()
        {
            var c = motor.Config;
            Topmost = c.EnBarra || c.SiempreArriba;
            TextOptions.SetTextFormattingMode(this, c.Escala == 1.0 ? TextFormattingMode.Display : TextFormattingMode.Ideal);
            marco.LayoutTransform = new ScaleTransform(c.Escala, c.Escala);
            marco.Background = new SolidColorBrush(Estilo.CFondo) { Opacity = c.Fondo };
            marco.BorderBrush = Estilo.Borde; marco.BorderThickness = new Thickness(1);
            marco.CornerRadius = new CornerRadius(c.EnBarra ? 8 : 14);
            marco.Padding = c.EnBarra ? new Thickness(11, 6, 11, 7) : new Thickness(16, 13, 16, 14);
            Cursor = Cursors.SizeAll;
            Dibujar(); Ubicar();
        }

        void Dibujar()
        {
            if (motor.Config.EnBarra)
            {
                marco.Child = Dibujo.Tira(motor);
                marco.ToolTip = new ToolTip
                {
                    Content = Dibujo.Tarjeta(motor, false, null, null), Background = new SolidColorBrush(Estilo.CFondo), BorderBrush = Estilo.Borde,
                    Padding = new Thickness(16, 13, 16, 14), HasDropShadow = true
                };
                ToolTipService.SetShowDuration(marco, 60000); ToolTipService.SetInitialShowDelay(marco, 250);
            }
            else
            {
                marco.ToolTip = null;
                marco.Child = Dibujo.Tarjeta(motor, true, ajustes, () => Mostrar(false));
            }
        }

        WF.Screen Pantalla()
        {
            return WF.Screen.AllScreens.FirstOrDefault(s => s.DeviceName == motor.Config.Pantalla) ?? WF.Screen.PrimaryScreen;
        }

        double Dpi { get { var s = PresentationSource.FromVisual(this); return s == null ? 1 : s.CompositionTarget.TransformToDevice.M11; } }

        static bool Barra(out Win32.Rect r, out Win32.Rect reloj)
        {
            reloj = new Win32.Rect();
            var b = Win32.FindWindow("Shell_TrayWnd", null);
            if (b == IntPtr.Zero || !Win32.GetWindowRect(b, out r)) { r = new Win32.Rect(); return false; }
            var t = Win32.FindWindowEx(b, IntPtr.Zero, "TrayNotifyWnd", null);
            if (t == IntPtr.Zero || !Win32.GetWindowRect(t, out reloj) || reloj.Ancho <= 0) { reloj = r; reloj.L = r.R - 8; }
            return r.Ancho > r.Alto;
        }

        void Ubicar()
        {
            if (h == IntPtr.Zero || arrastrando || !Querida) return;
            Win32.Rect yo; if (!Win32.GetWindowRect(h, out yo)) return;
            var c = motor.Config; int x, y; Win32.Rect b, t;
            if (c.EnBarra && Barra(out b, out t))
            {
                int margen = (int)(8 * Dpi);
                x = c.BarraIzquierda ? b.L + margen + c.BarraDx : t.L - yo.Ancho - margen - c.BarraDx;
                x = Math.Max(b.L, Math.Min(x, b.R - yo.Ancho));
                y = b.T + (b.Alto - yo.Alto) / 2;
            }
            else
            {
                var p = Pantalla(); var a = p.WorkingArea;
                x = c.Rincon.EndsWith("derecha") ? a.Right - yo.Ancho - c.Dx : a.Left + c.Dx;
                y = c.Rincon.StartsWith("abajo") ? a.Bottom - yo.Alto - c.Dy : a.Top + c.Dy;
                x = Math.Max(a.Left, Math.Min(x, a.Right - yo.Ancho));
                y = Math.Max(a.Top, Math.Min(y, a.Bottom - yo.Alto));
            }
            if (x != yo.L || y != yo.T) Win32.SetWindowPos(h, IntPtr.Zero, x, y, 0, 0, Win32.SinTamano | Win32.SinActivar | Win32.SinOrden);
        }

        /// <summary>Se esconde con pantalla completa y, en la barra, vuelve a quedar por encima cuando Windows la tapa.</summary>
        void Vigilar()
        {
            if (!Querida || arrastrando || h == IntPtr.Zero) return;
            var c = motor.Config; bool tapar;
            Win32.Rect b, t;
            if (c.EnBarra && Barra(out b, out t))
            {
                var p = WF.Screen.PrimaryScreen;
                bool escondida = b.T >= p.Bounds.Bottom - 6 || b.B <= p.Bounds.Top + 6;
                tapar = escondida || Win32.PantallaCompleta(p);
            }
            else tapar = c.SiempreArriba && Win32.PantallaCompleta(WF.Screen.FromHandle(h));
            if (tapar) { if (IsVisible) Hide(); return; }
            if (!IsVisible) Show();
            if (c.EnBarra)
            {
                Ubicar();
                Win32.SetWindowPos(h, Win32.Arriba, 0, 0, 0, 0, Win32.SinTamano | Win32.SinMover | Win32.SinActivar);
            }
        }

        void Tomar(object s, MouseButtonEventArgs e)
        {
            if (e.OriginalSource is DependencyObject && Dentro<Button>((DependencyObject)e.OriginalSource)) return;
            Win32.Punto a; Win32.Rect r0; Win32.GetCursorPos(out a); Win32.GetWindowRect(h, out r0);
            var c = motor.Config; bool movio = false;
            if (!CaptureMouse()) return;
            arrastrando = true;
            MouseEventHandler mover = null; MouseButtonEventHandler soltar = null; MouseEventHandler perder = null;
            Action fin = () =>
            {
                if (!arrastrando) return;
                MouseMove -= mover; MouseLeftButtonUp -= soltar; LostMouseCapture -= perder;
                arrastrando = false; ReleaseMouseCapture();
                if (movio) Guardar();
                Ubicar();
            };
            mover = (o, ev) =>
            {
                Win32.Punto p; Win32.GetCursorPos(out p);
                int dx = p.X - a.X, dy = p.Y - a.Y;
                if (!movio && Math.Abs(dx) + Math.Abs(dy) < 4) return;
                movio = true;
                Win32.SetWindowPos(h, IntPtr.Zero, r0.L + dx, c.EnBarra ? r0.T : r0.T + dy, 0, 0, Win32.SinTamano | Win32.SinActivar | Win32.SinOrden);
            };
            soltar = (o, ev) => { mover(o, ev); fin(); }; perder = (o, ev) => fin();
            MouseMove += mover; MouseLeftButtonUp += soltar; LostMouseCapture += perder;
        }

        static bool Dentro<T>(DependencyObject o) where T : DependencyObject
        {
            for (; o != null; o = o is Visual ? VisualTreeHelper.GetParent(o) : LogicalTreeHelper.GetParent(o)) if (o is T) return true;
            return false;
        }

        /// <summary>Recuerda el lugar respecto del rincón más cercano, para que aguante cambios de tamaño y de resolución.</summary>
        void Guardar()
        {
            var c = motor.Config; Win32.Rect r, b, t; Win32.GetWindowRect(h, out r);
            if (c.EnBarra && Barra(out b, out t))
            {
                int margen = (int)(8 * Dpi);
                c.BarraIzquierda = r.L + r.Ancho / 2 < (b.L + b.R) / 2;
                c.BarraDx = c.BarraIzquierda ? r.L - b.L - margen : t.L - margen - r.R;
            }
            else
            {
                var p = WF.Screen.FromHandle(h); var a = p.WorkingArea;
                bool der = r.L + r.Ancho / 2 > a.Left + a.Width / 2, aba = r.T + r.Alto / 2 > a.Top + a.Height / 2;
                c.Pantalla = p.DeviceName; c.Rincon = (aba ? "abajo" : "arriba") + "-" + (der ? "derecha" : "izquierda");
                c.Dx = Iman(der ? a.Right - r.R : r.L - a.Left); c.Dy = Iman(aba ? a.Bottom - r.B : r.T - a.Top);
            }
            c.Guardar();
        }

        /// <summary>Cerca del borde, se acomoda solo a una distancia prolija.</summary>
        int Iman(int d) { int m = (int)(16 * Dpi); return d < m * 2 ? m : d; }

        public void AlRincon(string r)
        {
            var c = motor.Config; int m = (int)(16 * Dpi);
            c.EnBarra = false; c.Rincon = r; c.Dx = c.Dy = m; c.Guardar(); Aplicar();
        }
    }
}
