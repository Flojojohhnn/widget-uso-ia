using System;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Input;
using System.Windows.Markup;
using System.Windows.Media;
using System.Windows.Shapes;
using UsoIA.Core;
using static UsoIA.Core.Idioma;

namespace UsoIA.UI
{
    static class Estilo
    {
        public static readonly Color CFondo = Color.FromRgb(0x1A, 0x1C, 0x20);
        public static readonly Brush Panel = B(0x23, 0x26, 0x2B), Borde = B(0x3A, 0x3E, 0x46), Riel = B(0x3A, 0x3F, 0x48),
            Texto = B(0xF4, 0xF5, 0xF7), Suave = B(0xB9, 0xBF, 0xCA), Tenue = B(0x9A, 0xA1, 0xAD),
            Bien = B(0x4C, 0xC3, 0x8A), Poco = B(0xF5, 0xB0, 0x41), Critico = B(0xFF, 0x6B, 0x6B), Apagado = B(0x7D, 0x84, 0x90),
            Acento = B(0xF0, 0x8A, 0x4B), AcentoTexto = B(0x1B, 0x12, 0x0C);

        static Brush B(byte r, byte g, byte b) { var x = new SolidColorBrush(Color.FromRgb(r, g, b)); x.Freeze(); return x; }

        /// <summary>El color depende siempre de lo que queda, se muestre lo usado o lo libre.</summary>
        public static Brush Segun(Medidor m) { return m.Libre <= 10 ? Critico : m.Libre <= 25 ? Poco : Bien; }

        public static TextBlock T(string s, double tam, Brush b, bool fuerte = false)
        {
            return new TextBlock
            {
                Text = s, FontSize = tam, Foreground = b, FontWeight = fuerte ? FontWeights.SemiBold : FontWeights.Normal,
                VerticalAlignment = VerticalAlignment.Center, TextTrimming = TextTrimming.CharacterEllipsis
            };
        }

        public static FrameworkElement Barra(double pct, Brush color, double alto, double ancho = double.NaN)
        {
            var g = new Grid { Height = alto, Width = ancho };
            g.Children.Add(new Border { Background = Riel, CornerRadius = new CornerRadius(alto / 2) });
            pct = Math.Max(0, Math.Min(100, pct));
            if (pct > 0)
            {
                var c = new Grid();
                c.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(pct, GridUnitType.Star), MinWidth = alto });
                c.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(100 - pct, GridUnitType.Star) });
                c.Children.Add(new Border { Background = color, CornerRadius = new CornerRadius(alto / 2) });
                g.Children.Add(c);
            }
            return g;
        }

        public static Button Boton(string s, bool fuerte, Action alTocar)
        {
            var b = new Button { Content = s, Style = (Style)Recursos[fuerte ? "Fuerte" : "Normal"] };
            b.Click += (o, e) => { e.Handled = true; alTocar(); };
            return b;
        }

        /// <summary>Botón de ícono, con nombre para lectores de pantalla.</summary>
        public static Button Icono(string glifo, string nombre, Action alTocar)
        {
            var b = new Button { Content = glifo, ToolTip = nombre, Style = (Style)Recursos["Icono"] };
            System.Windows.Automation.AutomationProperties.SetName(b, nombre);
            b.Click += (o, e) => { e.Handled = true; alTocar(); };
            return b;
        }

        public static ToggleButton Llave(bool valor, string nombre, Action<bool> cambio)
        {
            var c = new CheckBox { IsChecked = valor, Style = (Style)Recursos["Llave"] };
            System.Windows.Automation.AutomationProperties.SetName(c, nombre);
            c.Click += (o, e) => cambio(c.IsChecked == true);
            return c;
        }

        /// <summary>Fila de opciones donde queda marcada una sola.</summary>
        public static FrameworkElement Opciones(string grupo, string[] textos, int elegida, Action<int> cambio, int filas = 1)
        {
            var g = new UniformGrid { Rows = filas };
            for (int i = 0; i < textos.Length; i++)
            {
                int n = i;
                var r = new RadioButton { Content = textos[i], GroupName = grupo, IsChecked = i == elegida, Style = (Style)Recursos["Opcion"] };
                r.Click += (o, e) => cambio(n);
                g.Children.Add(r);
            }
            return new Border { Background = Panel, BorderBrush = Borde, BorderThickness = new Thickness(1), CornerRadius = new CornerRadius(8), Padding = new Thickness(2), Child = g };
        }

        static ResourceDictionary recursos;
        public static ResourceDictionary Recursos { get { return recursos ?? (recursos = (ResourceDictionary)XamlReader.Parse(Xaml)); } }

        const string Xaml = @"
<ResourceDictionary xmlns='http://schemas.microsoft.com/winfx/2006/xaml/presentation' xmlns:x='http://schemas.microsoft.com/winfx/2006/xaml'>
  <Style x:Key='Foco'><Setter Property='Control.Template'><Setter.Value><ControlTemplate>
    <Rectangle Margin='-3' RadiusX='9' RadiusY='9' Stroke='#F08A4B' StrokeThickness='2'/></ControlTemplate></Setter.Value></Setter></Style>
  <Style x:Key='Normal' TargetType='Button'>
    <Setter Property='Foreground' Value='#F4F5F7'/><Setter Property='Background' Value='#30343B'/><Setter Property='BorderBrush' Value='#4A4F59'/>
    <Setter Property='FontSize' Value='12.5'/><Setter Property='Padding' Value='14,6'/><Setter Property='Cursor' Value='Hand'/>
    <Setter Property='FocusVisualStyle' Value='{StaticResource Foco}'/>
    <Setter Property='Template'><Setter.Value><ControlTemplate TargetType='Button'>
      <Border x:Name='f' Background='{TemplateBinding Background}' BorderBrush='{TemplateBinding BorderBrush}' BorderThickness='1' CornerRadius='7' Padding='{TemplateBinding Padding}'>
        <ContentPresenter HorizontalAlignment='Center' VerticalAlignment='Center'/></Border>
      <ControlTemplate.Triggers><Trigger Property='IsMouseOver' Value='True'><Setter TargetName='f' Property='Opacity' Value='0.85'/></Trigger>
        <Trigger Property='IsEnabled' Value='False'><Setter TargetName='f' Property='Opacity' Value='0.5'/></Trigger></ControlTemplate.Triggers>
    </ControlTemplate></Setter.Value></Setter></Style>
  <Style x:Key='Fuerte' TargetType='Button' BasedOn='{StaticResource Normal}'>
    <Setter Property='Foreground' Value='#1B120C'/><Setter Property='Background' Value='#F08A4B'/><Setter Property='BorderBrush' Value='#F08A4B'/><Setter Property='FontWeight' Value='SemiBold'/></Style>
  <Style x:Key='Icono' TargetType='Button'>
    <Setter Property='FontFamily' Value='Segoe Fluent Icons, Segoe MDL2 Assets'/><Setter Property='FontSize' Value='12'/><Setter Property='Foreground' Value='#B9BFCA'/>
    <Setter Property='Width' Value='26'/><Setter Property='Height' Value='24'/><Setter Property='Cursor' Value='Hand'/><Setter Property='FocusVisualStyle' Value='{StaticResource Foco}'/>
    <Setter Property='Template'><Setter.Value><ControlTemplate TargetType='Button'>
      <Border x:Name='f' Background='Transparent' CornerRadius='6'><ContentPresenter HorizontalAlignment='Center' VerticalAlignment='Center'/></Border>
      <ControlTemplate.Triggers><Trigger Property='IsMouseOver' Value='True'><Setter TargetName='f' Property='Background' Value='#3A3F48'/><Setter Property='Foreground' Value='#FFFFFF'/></Trigger></ControlTemplate.Triggers>
    </ControlTemplate></Setter.Value></Setter></Style>
  <Style x:Key='Opcion' TargetType='RadioButton'>
    <Setter Property='Foreground' Value='#D5D9E0'/><Setter Property='FontSize' Value='12.5'/><Setter Property='Cursor' Value='Hand'/><Setter Property='FocusVisualStyle' Value='{StaticResource Foco}'/>
    <Setter Property='Template'><Setter.Value><ControlTemplate TargetType='RadioButton'>
      <Border x:Name='f' Background='Transparent' CornerRadius='6' Padding='8,6'><ContentPresenter HorizontalAlignment='Center' VerticalAlignment='Center'/></Border>
      <ControlTemplate.Triggers><Trigger Property='IsMouseOver' Value='True'><Setter TargetName='f' Property='Background' Value='#30343B'/></Trigger>
        <Trigger Property='IsChecked' Value='True'><Setter TargetName='f' Property='Background' Value='#F08A4B'/><Setter Property='Foreground' Value='#1B120C'/><Setter Property='FontWeight' Value='SemiBold'/></Trigger></ControlTemplate.Triggers>
    </ControlTemplate></Setter.Value></Setter></Style>
  <Style x:Key='Llave' TargetType='CheckBox'>
    <Setter Property='Cursor' Value='Hand'/><Setter Property='FocusVisualStyle' Value='{StaticResource Foco}'/>
    <Setter Property='Template'><Setter.Value><ControlTemplate TargetType='CheckBox'>
      <Border x:Name='f' Width='38' Height='22' CornerRadius='11' Background='#4A4F59'><Ellipse x:Name='p' Width='16' Height='16' Margin='3' Fill='#F4F5F7' HorizontalAlignment='Left'/></Border>
      <ControlTemplate.Triggers><Trigger Property='IsChecked' Value='True'><Setter TargetName='f' Property='Background' Value='#F08A4B'/><Setter TargetName='p' Property='HorizontalAlignment' Value='Right'/></Trigger></ControlTemplate.Triggers>
    </ControlTemplate></Setter.Value></Setter></Style>
</ResourceDictionary>";
    }

    /// <summary>Dibuja la tarjeta flotante y la tira de la barra de tareas a partir de las lecturas.</summary>
    static class Dibujo
    {
        const double AnchoTarjeta = 292;

        static bool Dudoso(Lectura l, Medidor m, DateTimeOffset ahora, int intervalo)
        {
            return m.Renovado(ahora) || l.Viejo(ahora, intervalo);
        }

        public static FrameworkElement Tarjeta(Motor m, bool conBotones, Action ajustes, Action ocultar)
        {
            var ahora = DateTimeOffset.Now; var c = m.Config;
            var pila = new StackPanel { Width = AnchoTarjeta };
            Panel botones = null;
            if (conBotones)
            {
                botones = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right, Margin = new Thickness(0, -3, -6, -3) };
                botones.Children.Add(Estilo.Icono("\uE72C", T("Refresh now", "Actualizar ahora"), m.RefrescarAMano));
                botones.Children.Add(Estilo.Icono("\uE713", T("Settings", "Ajustes"), ajustes));
                botones.Children.Add(Estilo.Icono("\uE8BB", T("Hide (the icon stays by the clock)", "Ocultar (queda el ícono junto al reloj)"), ocultar));
            }
            Seccion(pila, "Claude", m.Claude, true, m, ahora, botones);
            if (c.Gpt == true)
            {
                pila.Children.Add(new Border { Height = 1, Background = Estilo.Borde, Margin = new Thickness(0, 12, 0, 12) });
                Seccion(pila, "GPT", m.Codex, false, m, ahora, null);
            }
            return pila;
        }

        static void Seccion(Panel pila, string nombre, Lectura l, bool claude, Motor m, DateTimeOffset ahora, UIElement botones)
        {
            var c = m.Config;
            var cab = new Grid();
            var izq = new StackPanel { Orientation = Orientation.Horizontal };
            izq.Children.Add(Estilo.T(nombre, 14, Estilo.Texto, true));
            if (l.Plan != null) { var p = Estilo.T(l.Plan, 12, Estilo.Tenue); p.Margin = new Thickness(7, 1, 0, 0); izq.Children.Add(p); }
            cab.Children.Add(izq); if (botones != null) cab.Children.Add(botones);
            pila.Children.Add(cab);

            if (l.HayDatos)
            {
                foreach (var x in l.Medidores) pila.Children.Add(Fila(l, x, ahora, c));
                bool avisa = l.Estado != Estado.Ok && l.Estado != Estado.Cargando || l.Viejo(ahora, c.Intervalo);
                var pie = Estilo.T(Mensajes.Pie(l, ahora, c.Intervalo) + (m.Leyendo ? T("  ·  checking…", "  ·  consultando…") : ""), 11, avisa ? Estilo.Poco : Estilo.Tenue);
                pie.Margin = new Thickness(0, 10, 0, 0);
                pila.Children.Add(pie);
                return;
            }
            bool cargando = l.Estado == Estado.Cargando || (l.Estado == Estado.Ok);
            var t = Estilo.T(m.Esperando ? T("Finish in the window that opened", "Terminá en la ventana que se abrió") : cargando ? Mensajes.Titulo(Estado.Cargando, claude) : Mensajes.Titulo(l.Estado, claude), 13, cargando ? Estilo.Suave : Estilo.Texto, !cargando);
            t.Margin = new Thickness(0, 9, 0, 0); pila.Children.Add(t);
            if (cargando || m.Esperando) return;
            var d = Estilo.T(Mensajes.Detalle(l.Estado, claude), 12, Estilo.Suave);
            d.TextWrapping = TextWrapping.Wrap; d.Margin = new Thickness(0, 3, 0, 0); pila.Children.Add(d);
            var b = Mensajes.Boton(l.Estado);
            if (b == null) return;
            var bt = Estilo.Boton(b, true, () => m.Resolver(claude));
            bt.HorizontalAlignment = HorizontalAlignment.Left; bt.Margin = new Thickness(0, 10, 0, 0);
            pila.Children.Add(bt);
        }

        static FrameworkElement Fila(Lectura l, Medidor x, DateTimeOffset ahora, Config c)
        {
            bool renovado = x.Renovado(ahora), dudoso = Dudoso(l, x, ahora, c.Intervalo);
            int v = Medidas.Mostrar(x, c.Libre);
            var g = new StackPanel { Margin = new Thickness(0, 11, 0, 0) };
            var r = new Grid();
            r.ColumnDefinitions.Add(new ColumnDefinition());
            r.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            r.Children.Add(Estilo.T(x.Nombre, 12.5, Estilo.Suave));
            var num = new StackPanel { Orientation = Orientation.Horizontal };
            // "queda 63 %" en español, "63% left" en inglés.
            string sinDato = T("no data", "sin dato");
            var resto = Estilo.T(Mensajes.Resto(c.Libre), 11.5, Estilo.Tenue); resto.Margin = Idioma.Ingles ? new Thickness(5, 2, 0, 0) : new Thickness(8, 2, 5, 0);
            num.Children.Add(Estilo.T(renovado ? sinDato : v + T("%", " %"), renovado ? 12.5 : 16, dudoso ? Estilo.Apagado : Estilo.Texto, true));
            if (!renovado) num.Children.Insert(Idioma.Ingles ? 1 : 0, resto);
            Grid.SetColumn(num, 1); r.Children.Add(num);
            g.Children.Add(r);
            var b = Estilo.Barra(renovado ? 0 : v, dudoso ? Estilo.Apagado : Estilo.Segun(x), 8);
            b.Margin = new Thickness(0, 5, 0, 0); g.Children.Add(b);
            var s = Estilo.T(Mensajes.Renovacion(x, ahora), 11, Estilo.Tenue); s.Margin = new Thickness(0, 5, 0, 0);
            g.Children.Add(s);
            System.Windows.Automation.AutomationProperties.SetName(g, x.Nombre + ": " + (renovado ? sinDato : Mensajes.Porcentaje(v, c.Libre)));
            return g;
        }

        public static FrameworkElement Tira(Motor m)
        {
            var ahora = DateTimeOffset.Now;
            var p = new StackPanel { Orientation = Orientation.Horizontal, VerticalAlignment = VerticalAlignment.Center };
            Tramo(p, "Claude", m.Claude, true, m, ahora);
            if (m.Config.Gpt == true)
            {
                p.Children.Add(new Border { Width = 1, Height = 18, Background = Estilo.Borde, Margin = new Thickness(10, 0, 10, 0) });
                Tramo(p, "GPT", m.Codex, false, m, ahora);
            }
            return p;
        }

        static void Tramo(Panel p, string nombre, Lectura l, bool claude, Motor m, DateTimeOffset ahora)
        {
            p.Children.Add(Estilo.T(nombre, 12, Estilo.Texto, true));
            if (!l.HayDatos)
            {
                var t = Estilo.T(m.Esperando ? T("signing in…", "entrando…") : l.Estado == Estado.Ok || l.Estado == Estado.Cargando ? T("checking…", "consultando…") : Mensajes.Titulo(l.Estado, claude), 12, Estilo.Suave);
                t.Margin = new Thickness(7, 0, 0, 0); p.Children.Add(t); return;
            }
            // En la tira entran las dos principales; un límite por modelo aparece solo si está por agotarse.
            int n = 0;
            foreach (var x in l.Medidores)
            {
                bool principal = n < 2 && x.Id != null && !x.Id.Contains(":");
                if (principal) n++; else if (x.Libre > 25) continue;
                bool ren = x.Renovado(ahora), dud = Dudoso(l, x, ahora, m.Config.Intervalo);
                int v = Medidas.Mostrar(x, m.Config.Libre);
                var c = Estilo.T(x.Corto, 11, Estilo.Suave); c.Margin = new Thickness(9, 0, 5, 0); p.Children.Add(c);
                p.Children.Add(Estilo.Barra(ren ? 0 : v, dud ? Estilo.Apagado : Estilo.Segun(x), 6, 40));
                var t = Estilo.T(ren ? "--" : v + "%", 12, dud ? Estilo.Apagado : Estilo.Texto, true); t.Margin = new Thickness(5, 0, 0, 0); p.Children.Add(t);
            }
            if (l.Estado != Estado.Ok && l.Estado != Estado.Cargando) { var a = Estilo.T("!", 12, Estilo.Poco, true); a.Margin = new Thickness(6, 0, 0, 0); p.Children.Add(a); }
        }
    }
}
