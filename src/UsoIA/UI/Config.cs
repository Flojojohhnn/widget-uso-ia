using System;
using System.Collections.Generic;
using System.IO;
using Microsoft.Win32;
using UsoIA.Core;

namespace UsoIA.UI
{
    /// <summary>Preferencias del widget. Acá no hay ni usuario, ni clave, ni token.</summary>
    sealed class Config
    {
        public static readonly string Carpeta = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "UsoIA");
        static string Archivo { get { return Path.Combine(Carpeta, "config.json"); } }
        static string Ultimo { get { return Path.Combine(Carpeta, "ultimo-dato.json"); } }
        const string ClaveRun = @"Software\Microsoft\Windows\CurrentVersion\Run";

        public bool EnBarra;
        public bool BarraIzquierda;
        public int BarraDx;
        public string Rincon = "abajo-derecha";
        public int Dx = 16, Dy = 16;
        public string Pantalla;
        public bool Libre = true;
        public double Escala = 1.0;
        public double Fondo = 0.96;
        public bool SiempreArriba = true;
        public int Intervalo = 5;
        public bool? Gpt;
        public string RutaClaude, RutaCodex;
        public bool TuvoClaude, TuvoCodex, Presentado;
        public bool Ingles = true;
        /// <summary>Lo deja el instalador con el idioma que se eligió ahí. Se usa una sola vez.</summary>
        static string DelInstalador { get { return Path.Combine(Carpeta, "idioma.txt"); } }

        public static Config Cargar()
        {
            var c = Leer();
            try
            {
                if (File.Exists(DelInstalador))
                {
                    c.Ingles = File.ReadAllText(DelInstalador).Trim() != "es";
                    c.Guardar(); File.Delete(DelInstalador);
                }
            }
            catch (Exception) { }
            return c;
        }

        static Config Leer()
        {
            var c = new Config();
            object o;
            try { if (!File.Exists(Archivo) || !Json.Intentar(File.ReadAllText(Archivo), out o)) return c; }
            catch (Exception) { return c; }
            c.EnBarra = Json.Logico(o, "enBarra") ?? c.EnBarra;
            c.BarraIzquierda = Json.Logico(o, "barraIzquierda") ?? c.BarraIzquierda;
            c.BarraDx = (int)(Json.Numero(o, "barraDx") ?? 0);
            c.Rincon = Json.Texto(o, "rincon") ?? c.Rincon;
            c.Dx = (int)(Json.Numero(o, "dx") ?? c.Dx);
            c.Dy = (int)(Json.Numero(o, "dy") ?? c.Dy);
            c.Pantalla = Json.Texto(o, "pantalla");
            c.Libre = Json.Logico(o, "libre") ?? c.Libre;
            c.Escala = Entre(Json.Numero(o, "escala") ?? 1, 0.8, 1.6);
            c.Fondo = Entre(Json.Numero(o, "fondo") ?? c.Fondo, 0.75, 1);
            c.SiempreArriba = Json.Logico(o, "siempreArriba") ?? c.SiempreArriba;
            c.Intervalo = (int)Entre(Json.Numero(o, "intervalo") ?? 5, 3, 60);
            c.Gpt = Json.Logico(o, "gpt");
            c.RutaClaude = Json.Texto(o, "rutaClaude");
            c.RutaCodex = Json.Texto(o, "rutaCodex");
            c.TuvoClaude = Json.Logico(o, "tuvoClaude") ?? false;
            c.TuvoCodex = Json.Logico(o, "tuvoCodex") ?? false;
            c.Presentado = Json.Logico(o, "presentado") ?? false;
            // La versión 1.0 estaba solo en español y no guardaba el idioma: a quien ya la usaba le sigue en español.
            c.Ingles = Json.Texto(o, "idioma") == "en";
            return c;
        }

        static double Entre(double v, double a, double b) { return v < a ? a : v > b ? b : v; }

        public void Guardar()
        {
            Escribir(Archivo, Json.Escribir(new Dictionary<string, object> {
                { "enBarra", EnBarra }, { "barraIzquierda", BarraIzquierda }, { "barraDx", BarraDx }, { "rincon", Rincon },
                { "dx", Dx }, { "dy", Dy }, { "pantalla", Pantalla }, { "libre", Libre }, { "escala", Escala }, { "fondo", Fondo },
                { "siempreArriba", SiempreArriba }, { "intervalo", Intervalo }, { "gpt", Gpt }, { "rutaClaude", RutaClaude },
                { "rutaCodex", RutaCodex }, { "tuvoClaude", TuvoClaude }, { "tuvoCodex", TuvoCodex }, { "presentado", Presentado },
                { "idioma", Ingles ? "en" : "es" } }));
        }

        static void Escribir(string f, string t)
        {
            try
            {
                Directory.CreateDirectory(Carpeta);
                File.WriteAllText(f + ".tmp", t);
                if (File.Exists(f)) File.Replace(f + ".tmp", f, null); else File.Move(f + ".tmp", f);
            }
            catch (Exception e) { Registro.Anotar("No pude guardar " + Path.GetFileName(f) + ": " + e.GetType().Name); }
        }

        /// <summary>Guarda solo porcentajes y horas, para mostrarlos (con su hora real) apenas arranca.</summary>
        public static void GuardarUltimo(Lectura claude, Lectura codex)
        {
            Escribir(Ultimo, Json.Escribir(new Dictionary<string, object> {
                { "claude", claude.HayDatos ? claude.AJson() : null }, { "codex", codex.HayDatos ? codex.AJson() : null } }));
        }

        public static void CargarUltimo(out Lectura claude, out Lectura codex)
        {
            object o = null;
            try { if (File.Exists(Ultimo)) Json.Intentar(File.ReadAllText(Ultimo), out o); } catch (Exception) { }
            claude = Lectura.DeJson(Json.En(o, "claude"));
            codex = Lectura.DeJson(Json.En(o, "codex"));
        }

        public static bool ConWindows
        {
            get
            {
                using (var k = Registry.CurrentUser.OpenSubKey(ClaveRun)) return k != null && k.GetValue("UsoIA") != null;
            }
            set
            {
                using (var k = Registry.CurrentUser.CreateSubKey(ClaveRun))
                {
                    if (value) k.SetValue("UsoIA", "\"" + System.Reflection.Assembly.GetExecutingAssembly().Location + "\"");
                    else k.DeleteValue("UsoIA", false);
                }
            }
        }

        /// <summary>PATH actual del registro: sirve para encontrar un programa recién instalado sin reiniciar.</summary>
        public static string PathRegistro()
        {
            try
            {
                using (var a = Registry.CurrentUser.OpenSubKey("Environment"))
                using (var b = Registry.LocalMachine.OpenSubKey(@"SYSTEM\CurrentControlSet\Control\Session Manager\Environment"))
                    return Convert.ToString(a == null ? "" : a.GetValue("Path")) + ";" + Convert.ToString(b == null ? "" : b.GetValue("Path"));
            }
            catch (Exception) { return ""; }
        }
    }

    /// <summary>Registro chico, solo con cambios de estado. Nunca guarda lo que contestan los programas.</summary>
    static class Registro
    {
        static readonly object Llave = new object();
        public static void Anotar(string s)
        {
            try
            {
                lock (Llave)
                {
                    Directory.CreateDirectory(Config.Carpeta);
                    var f = Path.Combine(Config.Carpeta, "registro.txt");
                    if (File.Exists(f) && new FileInfo(f).Length > 100000) File.Delete(f);
                    File.AppendAllText(f, DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss") + "  " + s + Environment.NewLine);
                }
            }
            catch (Exception) { }
        }
    }
}
