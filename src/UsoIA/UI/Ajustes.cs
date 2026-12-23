using System;
using System.Collections.Generic;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Documents;
using System.Windows.Interop;
using System.Windows.Media;
using UsoIA.Core;
using static UsoIA.Core.Idioma;

namespace UsoIA.UI
{
    sealed class Ajustes : Window
    {
        readonly Motor motor; readonly Action aplicar; readonly Action<string> alRincon;
        readonly StackPanel cuentas = new StackPanel();
        readonly StackPanel p = new StackPanel { Margin = new Thickness(22, 16, 22, 20) };
        bool enIngles;

        public Ajustes(Motor m, Action aplicarCambios, Action<string> rincon)
        {
            motor = m; aplicar = aplicarCambios; alRincon = rincon;
            Width = 500; SizeToContent = SizeToContent.Height; ResizeMode = ResizeMode.CanMinimize;
            MaxHeight = SystemParameters.WorkArea.Height - 20;
            WindowStartupLocation = WindowStartupLocation.CenterScreen;
            Background = new SolidColorBrush(Estilo.CFondo); Foreground = Estilo.Texto;
            FontFamily = new FontFamily("Segoe UI Variable Text, Segoe UI"); UseLayoutRounding = true;
            TextOptions.SetTextFormattingMode(this, TextFormattingMode.Display);
            Icon = Bandeja.IconoVentana();
            SourceInitialized += (s, e) => { int si = 1; Win32.DwmSetWindowAttribute(new WindowInteropHelper(this).Handle, 20, ref si, 4); };
            motor.Cambio += AlCambiar; Closed += (s, e) => motor.Cambio -= AlCambiar;
            Armar();
            Content = new ScrollViewer { Content = p, VerticalScrollBarVisibility = ScrollBarVisibility.Auto };
        }

        void AlCambiar() { if (enIngles != Idioma.Ingles) Armar(); else Cuentas(); }

        void Armar()
        {
            enIngles = Idioma.Ingles;
            Title = "Uso IA: " + T("settings", "ajustes");

            p.Children.Clear();
            p.Children.Add(Titulo(T("Accounts", "Cuentas"))); p.Children.Add(cuentas); Cuentas();
            var c = motor.Config;

            p.Children.Add(Titulo(T("Where it shows", "Dónde se ve")));
            var lugar = new StackPanel();
            var rincones = new[] { "arriba-izquierda", "arriba-derecha", "abajo-izquierda", "abajo-derecha" };
            var filaRincon = Fila(T("Corner", "Rincón"), Estilo.Opciones("rincon", new[] { T("Top left", "Arriba, izquierda"), T("Top right", "Arriba, derecha"), T("Bottom left", "Abajo, izquierda"), T("Bottom right", "Abajo, derecha") }, Array.IndexOf(rincones, c.Rincon), i => alRincon(rincones[i]), 2));
            var filaLado = Fila(T("Taskbar side", "Lado de la barra"), Estilo.Opciones("lado", new[] { T("Left", "Izquierda"), T("Near the clock", "Junto al reloj") }, c.BarraIzquierda ? 0 : 1, i => { c.BarraIzquierda = i == 0; c.BarraDx = 0; Listo(); }));
            Action ver = () => { filaRincon.Visibility = c.EnBarra ? Visibility.Collapsed : Visibility.Visible; filaLado.Visibility = c.EnBarra ? Visibility.Visible : Visibility.Collapsed; };
            lugar.Children.Add(Fila(T("Place", "Lugar"), Estilo.Opciones("modo", new[] { T("Floating", "Flotando"), T("Taskbar", "Barra de tareas") }, c.EnBarra ? 1 : 0, i => { c.EnBarra = i == 1; ver(); Listo(); })));
            lugar.Children.Add(filaRincon); lugar.Children.Add(filaLado); ver();
            p.Children.Add(lugar);
            p.Children.Add(Nota(T("You can also drag it anywhere with the mouse.", "También lo podés arrastrar con el mouse a donde quieras.")));
            p.Children.Add(Fila(T("Always on top", "Siempre por encima"), Der(Estilo.Llave(c.SiempreArriba, T("Always on top of other windows", "Siempre por encima de las otras ventanas"), v => { c.SiempreArriba = v; Listo(); }))));

            p.Children.Add(Titulo(T("How it looks", "Cómo se ve")));
            p.Children.Add(Fila(T("Bars show", "Las barras muestran"), Estilo.Opciones("libre", new[] { T("What's left", "Lo que queda"), T("What's used", "Lo usado") }, c.Libre ? 0 : 1, i => { c.Libre = i == 0; Listo(); })));
            var escalas = new[] { 0.9, 1.0, 1.25 };
            p.Children.Add(Fila(T("Size", "Tamaño"), Estilo.Opciones("tam", new[] { T("Small", "Chico"), T("Normal", "Normal"), T("Large", "Grande") }, c.Escala < 0.95 ? 0 : c.Escala > 1.1 ? 2 : 1, i => { c.Escala = escalas[i]; Listo(); })));
            var fondos = new[] { 1.0, 0.88, 0.76 };
            p.Children.Add(Fila(T("Background", "Fondo"), Estilo.Opciones("fondo", new[] { T("Solid", "Lleno"), T("Soft", "Suave"), T("See-through", "Transparente") }, c.Fondo > 0.94 ? 0 : c.Fondo > 0.8 ? 1 : 2, i => { c.Fondo = fondos[i]; Listo(); })));

            p.Children.Add(Titulo(T("General", "Funcionamiento")));
            p.Children.Add(Fila(T("Language", "Idioma"), Estilo.Opciones("idioma", new[] { "English", "Español" }, c.Ingles ? 0 : 1, i => motor.CambiarIdioma(i == 0))));
            var mins = new[] { 3, 5, 10, 15 };
            p.Children.Add(Fila(T("Refresh every", "Actualizar cada"), Estilo.Opciones("min", new[] { "3 min", "5 min", "10 min", "15 min" }, Array.IndexOf(mins, c.Intervalo), i => { c.Intervalo = mins[i]; Listo(); })));
            p.Children.Add(Fila(T("Open with Windows", "Abrir con Windows"), Der(Estilo.Llave(Config.ConWindows, T("Open with Windows", "Abrir con Windows"), v => { try { Config.ConWindows = v; } catch (Exception) { Registro.Anotar("No pude cambiar el inicio con Windows"); } }))));
        }

        void Listo() { motor.Config.Guardar(); aplicar(); }

        static TextBlock Titulo(string s) { var t = Estilo.T(s, 13, Estilo.Acento, true); t.Margin = new Thickness(0, 14, 0, 6); return t; }
        static TextBlock Nota(string s) { var t = Estilo.T(s, 11.5, Estilo.Tenue); t.TextWrapping = TextWrapping.Wrap; t.Margin = new Thickness(0, 5, 0, 3); return t; }
        static FrameworkElement Der(FrameworkElement e) { e.HorizontalAlignment = HorizontalAlignment.Right; return e; }

        static Grid Fila(string s, FrameworkElement control)
        {
            var g = new Grid { Margin = new Thickness(0, 4, 0, 4), MinHeight = 30 };
            g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(150) }); g.ColumnDefinitions.Add(new ColumnDefinition());
            g.Children.Add(Estilo.T(s, 13, Estilo.Texto)); Grid.SetColumn(control, 1); control.VerticalAlignment = VerticalAlignment.Center; g.Children.Add(control);
            return g;
        }

        void Cuentas()
        {
            cuentas.Children.Clear();
            cuentas.Children.Add(Cuenta("Claude", motor.Claude, true, null));
            var llave = Estilo.Llave(motor.Config.Gpt == true, T("Show GPT", "Mostrar GPT"), v => { motor.Config.Gpt = v; if (v) motor.Refrescar(); Listo(); Cuentas(); });
            cuentas.Children.Add(Cuenta(T("GPT, via Codex", "GPT, por Codex"), motor.Codex, false, llave));
        }

        FrameworkElement Cuenta(string nombre, Lectura l, bool claude, FrameworkElement llave)
        {
            var g = new Grid(); g.ColumnDefinitions.Add(new ColumnDefinition()); g.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            var t = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
            t.Children.Add(Estilo.T(nombre + (l.Plan != null ? " " + l.Plan : ""), 13.5, Estilo.Texto, true));
            string d; Brush color = Estilo.Suave; bool apagado = !claude && motor.Config.Gpt != true;
            if (apagado) d = T("Off. Shows your ChatGPT plan limits as reported by Codex.", "Apagado. Muestra los límites de tu plan de ChatGPT que informa Codex.");
            else if (motor.Esperando) d = T("Finish in the window that opened.", "Terminá en la ventana que se abrió.");
            else if (l.Estado == Estado.Ok) { d = T("Connected. ", "Conectada. ") + Mensajes.Pie(l, DateTimeOffset.Now, motor.Config.Intervalo) + "."; color = Estilo.Bien; }
            else if (l.Estado == Estado.Cargando) d = T("Checking…", "Consultando…");
            else { d = Mensajes.Titulo(l.Estado, claude) + ". " + Mensajes.Detalle(l.Estado, claude); color = Estilo.Poco; }
            var dt = Estilo.T(d, 12, color); dt.TextWrapping = TextWrapping.Wrap; dt.Margin = new Thickness(0, 2, 10, 0); t.Children.Add(dt);
            g.Children.Add(t);
            var der = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
            var b = apagado || motor.Esperando ? null : Mensajes.Boton(l.Estado);
            if (b != null) der.Children.Add(Estilo.Boton(b, true, () => motor.Resolver(claude)));
            else if (l.Estado == Estado.Ok && !motor.Esperando && !apagado) der.Children.Add(Estilo.Boton(T("Switch account", "Cambiar cuenta"), false, () => motor.Entrar(claude)));
            if (llave != null) { llave.Margin = new Thickness(12, 0, 0, 0); llave.VerticalAlignment = VerticalAlignment.Center; der.Children.Add(llave); }
            Grid.SetColumn(der, 1); g.Children.Add(der);
            return new Border { Background = Estilo.Panel, BorderBrush = Estilo.Borde, BorderThickness = new Thickness(1), CornerRadius = new CornerRadius(10), Padding = new Thickness(14, 10, 12, 11), Margin = new Thickness(0, 0, 0, 8), Child = g };
        }
    }
}
