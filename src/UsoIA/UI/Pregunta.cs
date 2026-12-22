using System.Windows;
using System.Windows.Controls;
using System.Windows.Interop;
using System.Windows.Media;

namespace UsoIA.UI
{
    /// <summary>Pregunta corta, con el mismo aspecto del widget y siempre a la vista.</summary>
    static class Pregunta
    {
        public static bool Hacer(string titulo, string texto, string si, string no)
        {
            var w = new Window
            {
                Title = "Uso IA: " + titulo, Width = 420, SizeToContent = SizeToContent.Height, ResizeMode = ResizeMode.NoResize, Topmost = true,
                WindowStartupLocation = WindowStartupLocation.CenterScreen, Background = new SolidColorBrush(Estilo.CFondo),
                FontFamily = new FontFamily("Segoe UI Variable Text, Segoe UI"), Icon = Bandeja.IconoVentana()
            };
            TextOptions.SetTextFormattingMode(w, TextFormattingMode.Display);
            w.SourceInitialized += (s, e) => { int uno = 1; Win32.DwmSetWindowAttribute(new WindowInteropHelper(w).Handle, 20, ref uno, 4); };
            w.Loaded += (s, e) => { Win32.SetForegroundWindow(new WindowInteropHelper(w).Handle); w.Activate(); };
            var p = new StackPanel { Margin = new Thickness(22, 18, 22, 20) };
            var t = Estilo.T(texto, 13, Estilo.Texto); t.TextWrapping = TextWrapping.Wrap; t.LineHeight = 19; p.Children.Add(t);
            var f = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right, Margin = new Thickness(0, 18, 0, 0) };
            bool r = false;
            if (no != null) { var b = Estilo.Boton(no, false, w.Close); b.IsCancel = true; b.Margin = new Thickness(0, 0, 8, 0); f.Children.Add(b); }
            var a = Estilo.Boton(si, true, () => { r = true; w.Close(); }); a.IsDefault = true; f.Children.Add(a);
            p.Children.Add(f); w.Content = p; w.ShowDialog();
            return r;
        }
    }
}
