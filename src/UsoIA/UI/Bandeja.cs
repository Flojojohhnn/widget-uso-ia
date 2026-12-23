using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Text;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Windows.Media.Imaging;
using UsoIA.Core;
using static UsoIA.Core.Idioma;
using WF = System.Windows.Forms;

namespace UsoIA.UI
{
    /// <summary>Ícono junto al reloj, con el número de la sesión, y el menú del widget.</summary>
    sealed class Bandeja : IDisposable
    {
        readonly WF.NotifyIcon icono = new WF.NotifyIcon();
        readonly WF.ContextMenuStrip menu = new WF.ContextMenuStrip();
        readonly Motor motor; readonly Func<bool> visible; readonly Action<bool> mostrar; readonly Action ajustes, aplicar, salir;
        IntPtr hIcono = IntPtr.Zero;

        public Bandeja(Motor m, Func<bool> estaVisible, Action<bool> mostrarVentana, Action abrirAjustes, Action aplicarCambios, Action cerrar)
        {
            motor = m; visible = estaVisible; mostrar = mostrarVentana; ajustes = abrirAjustes; aplicar = aplicarCambios; salir = cerrar;
            menu.Renderer = new WF.ToolStripProfessionalRenderer(new Oscuro()) { RoundedEdges = false };
            menu.BackColor = Color.FromArgb(0x23, 0x26, 0x2B); menu.ForeColor = Color.FromArgb(0xF4, 0xF5, 0xF7); menu.ShowImageMargin = false; menu.ShowCheckMargin = true;
            menu.Font = new Font("Segoe UI", 9.5f);
            menu.Opening += (s, e) => { e.Cancel = false; Armar(); };
            Armar();
            icono.ContextMenuStrip = menu;
            icono.MouseClick += (s, e) => { if (e.Button == WF.MouseButtons.Left) mostrar(!visible()); };
            motor.Cambio += Pintar; Pintar();
            icono.Visible = true;
        }

        void Armar()
        {
            menu.Items.Clear(); var c = motor.Config;
            Agregar(T("Refresh now", "Actualizar ahora"), false, motor.RefrescarAMano);
            Agregar(visible() ? T("Hide", "Ocultar") : T("Show", "Mostrar"), false, () => mostrar(!visible()));
            menu.Items.Add(new WF.ToolStripSeparator());
            Agregar(T("Floating on the desktop", "Flotando en el escritorio"), !c.EnBarra, () => { c.EnBarra = false; Listo(); });
            Agregar(T("On the taskbar", "En la barra de tareas"), c.EnBarra, () => { c.EnBarra = true; Listo(); });
            menu.Items.Add(new WF.ToolStripSeparator());
            Agregar(T("Show what's left", "Mostrar lo que queda"), c.Libre, () => { c.Libre = true; Listo(); });
            Agregar(T("Show what's used", "Mostrar lo usado"), !c.Libre, () => { c.Libre = false; Listo(); });
            menu.Items.Add(new WF.ToolStripSeparator());
            Agregar(T("Settings…", "Ajustes…"), false, ajustes);
            menu.Items.Add(new WF.ToolStripSeparator());
            // Cada idioma con su propio nombre, para encontrarlo aunque no se entienda el resto.
            Agregar("English", c.Ingles, () => motor.CambiarIdioma(true));
            Agregar("Español", !c.Ingles, () => motor.CambiarIdioma(false));
            menu.Items.Add(new WF.ToolStripSeparator());
            Agregar(T("Exit", "Salir"), false, salir);
        }

        void Agregar(string s, bool marcado, Action a)
        {
            var i = new WF.ToolStripMenuItem(s) { Checked = marcado, ForeColor = menu.ForeColor, Padding = new WF.Padding(0, 3, 0, 3) };
            i.Click += (o, e) => a();
            menu.Items.Add(i);
        }

        void Listo() { motor.Config.Guardar(); aplicar(); if (!visible()) mostrar(true); Pintar(); }

        public void AbrirMenu()
        {
            Win32.SetForegroundWindow(menu.Handle);
            menu.Show(WF.Cursor.Position);
        }

        void Pintar()
        {
            var ahora = DateTimeOffset.Now; var l = motor.Claude; var libre = motor.Config.Libre;
            var m = l.HayDatos ? l.Medidores[0] : null;
            string n = "?"; Color col = Color.FromArgb(0xB9, 0xBF, 0xCA);
            if (m != null && !m.Renovado(ahora))
            {
                n = Medidas.Mostrar(m, libre).ToString();
                col = l.Viejo(ahora, motor.Config.Intervalo) ? col : m.Libre <= 10 ? Color.FromArgb(0xFF, 0x6B, 0x6B) : m.Libre <= 25 ? Color.FromArgb(0xF5, 0xB0, 0x41) : Color.FromArgb(0x4C, 0xC3, 0x8A);
            }
            int t = Math.Max(16, WF.SystemInformation.SmallIconSize.Width);
            using (var b = new Bitmap(t, t))
            {
                using (var g = Graphics.FromImage(b))
                using (var fondo = new SolidBrush(Color.FromArgb(0x1A, 0x1C, 0x20)))
                using (var tinta = new SolidBrush(col))
                using (var f = new Font("Segoe UI", t * (n.Length > 2 ? 0.44f : 0.62f), FontStyle.Bold, GraphicsUnit.Pixel))
                using (var fmt = new StringFormat(StringFormat.GenericTypographic) { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center })
                using (var forma = Redondo(new RectangleF(0, 0, t - 0.5f, t - 0.5f), t * 0.22f))
                {
                    g.SmoothingMode = SmoothingMode.AntiAlias; g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
                    g.FillPath(fondo, forma);
                    g.DrawString(n, f, tinta, new RectangleF(0, 0, t, t), fmt);
                }
                var nuevo = b.GetHicon(); icono.Icon = Icon.FromHandle(nuevo);
                if (hIcono != IntPtr.Zero) Win32.DestroyIcon(hIcono);
                hIcono = nuevo;
            }
            string s = l.HayDatos
                ? "Claude " + Mensajes.Resto(libre) + ": " + string.Join(", ", l.Medidores.Take(2).Select(x => x.Corto + " " + (x.Renovado(ahora) ? T("no data", "sin dato") : Medidas.Mostrar(x, libre) + "%")))
                : "Claude: " + Mensajes.Titulo(l.Estado == Estado.Ok ? Estado.Cargando : l.Estado, true);
            icono.Text = s.Length > 63 ? s.Substring(0, 63) : s;
        }

        static GraphicsPath Redondo(RectangleF r, float d)
        {
            d *= 2; var p = new GraphicsPath();
            p.AddArc(r.X, r.Y, d, d, 180, 90); p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
            p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90); p.AddArc(r.X, r.Bottom - d, d, d, 90, 90); p.CloseFigure();
            return p;
        }

        public static BitmapSource IconoVentana()
        {
            using (var s = Assembly.GetExecutingAssembly().GetManifestResourceStream("UsoIA.ico"))
                return BitmapFrame.Create(s, BitmapCreateOptions.None, BitmapCacheOption.OnLoad);
        }

        public void Dispose()
        {
            icono.Visible = false; icono.Dispose(); menu.Dispose();
            if (hIcono != IntPtr.Zero) Win32.DestroyIcon(hIcono);
        }

        sealed class Oscuro : WF.ProfessionalColorTable
        {
            static readonly Color F = Color.FromArgb(0x23, 0x26, 0x2B), S = Color.FromArgb(0x3A, 0x3F, 0x48), A = Color.FromArgb(0xF0, 0x8A, 0x4B);
            public Oscuro() { UseSystemColors = false; }
            public override Color ToolStripDropDownBackground { get { return F; } }
            public override Color ImageMarginGradientBegin { get { return F; } }
            public override Color ImageMarginGradientMiddle { get { return F; } }
            public override Color ImageMarginGradientEnd { get { return F; } }
            public override Color MenuBorder { get { return S; } }
            public override Color MenuItemBorder { get { return S; } }
            public override Color MenuItemSelected { get { return S; } }
            public override Color MenuItemSelectedGradientBegin { get { return S; } }
            public override Color MenuItemSelectedGradientEnd { get { return S; } }
            public override Color SeparatorDark { get { return S; } }
            public override Color SeparatorLight { get { return S; } }
            public override Color CheckBackground { get { return A; } }
            public override Color CheckSelectedBackground { get { return A; } }
            public override Color CheckPressedBackground { get { return A; } }
            public override Color ButtonSelectedBorder { get { return A; } }
        }
    }
}
