using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Threading;

namespace UsoIA.Core
{
    /// <summary>
    /// Límites de Codex incluidos en el plan de ChatGPT. Se los pide al Codex oficial por su interfaz
    /// documentada (codex app-server, método account/rateLimits/read). No gasta tokens ni lee credenciales.
    /// Son las ventanas que informa OpenAI para Codex; en algunos planes ChatGPT y Codex comparten el mismo cupo.
    /// </summary>
    public sealed class FuenteCodex
    {
        public string RutaManual;
        public string PathExtra;
        public string Carpeta;
        public bool TuvoSesion;
        public Func<bool> HayInternet = () => true;
        public int EsperaMs = 30000;

        public string Ubicar()
        {
            if (!Procesos.EsWindows) return Procesos.Buscar(new[] { RutaManual }, new[] { "codex" }, PathExtra);
            var ad = Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData);
            var la = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
            return Procesos.Buscar(new[] {
                RutaManual,
                Path.Combine(la, "Programs", "OpenAI", "Codex", "bin", "codex.exe"),
                Path.Combine(ad, "npm", "codex.cmd") }, new[] { "codex.exe", "codex.cmd" }, PathExtra);
        }

        public Lectura Leer()
        {
            var exe = Ubicar();
            if (exe == null) return Lectura.De(Estado.NoInstalado);
            object cuenta, limites;
            if (!Preguntar(exe, out cuenta, out limites)) return Lectura.De(HayInternet() ? Estado.Error : Estado.SinInternet);
            var l = Interpretar(cuenta, limites);
            if (l.Estado == Estado.Ok || l.Estado == Estado.NoDisponible) TuvoSesion = true;
            if (l.Estado == Estado.SinConectar && TuvoSesion) l.Estado = Estado.Vencido;
            if (l.Estado == Estado.NoDisponible && !HayInternet()) l.Estado = Estado.SinInternet;
            return l;
        }

        bool Preguntar(string exe, out object cuenta, out object limites)
        {
            object rc = null, rl = null;
            var psi = Procesos.Preparar(exe, new[] { "app-server" }, Carpeta);
            var env = psi.EnvironmentVariables;
            if (env.ContainsKey("OPENAI_API_KEY")) env.Remove("OPENAI_API_KEY");
            using (var inicio = new ManualResetEvent(false))
            using (var fin = new ManualResetEvent(false))
            using (var p = new Process { StartInfo = psi })
            {
                p.OutputDataReceived += (s, e) =>
                {
                    object o;
                    if (e.Data == null) { Avisar(inicio); Avisar(fin); return; }
                    if (!Json.Intentar(e.Data, out o)) return;
                    var id = Json.Numero(o, "id");
                    if (id == 1) Avisar(inicio);
                    else if (id == 2) rc = o;
                    else if (id == 3) rl = o;
                    if (rc != null && rl != null) Avisar(fin);
                };
                p.ErrorDataReceived += (s, e) => { };
                p.Start();
                p.BeginOutputReadLine(); p.BeginErrorReadLine();
                try
                {
                    Enviar(p, "{\"id\":1,\"method\":\"initialize\",\"params\":{\"clientInfo\":{\"name\":\"uso_ia\",\"title\":\"Uso IA\",\"version\":\"1.0\"}}}");
                    if (inicio.WaitOne(EsperaMs))
                    {
                        Enviar(p, "{\"method\":\"initialized\"}");
                        Enviar(p, "{\"id\":2,\"method\":\"account/read\",\"params\":{}}");
                        Enviar(p, "{\"id\":3,\"method\":\"account/rateLimits/read\"}");
                        fin.WaitOne(EsperaMs);
                    }
                }
                catch (IOException) { }
                try { p.StandardInput.Close(); } catch (IOException) { }
                if (!p.WaitForExit(1500)) Procesos.Matar(p);
                p.WaitForExit(3000);
            }
            cuenta = rc; limites = rl;
            return rc != null || rl != null;
        }

        static void Avisar(ManualResetEvent e) { try { e.Set(); } catch (ObjectDisposedException) { } }

        static void Enviar(Process p, string s)
        {
            // Bytes UTF-8 sin BOM: la codificación por defecto de la consola podría agregarlo.
            var b = new System.Text.UTF8Encoding(false).GetBytes(s + "\n");
            p.StandardInput.BaseStream.Write(b, 0, b.Length);
            p.StandardInput.BaseStream.Flush();
        }

        public static Lectura Interpretar(object cuenta, object limites)
        {
            if (cuenta != null && Json.En(cuenta, "result") != null && Json.En(cuenta, "result", "account") == null)
                return Lectura.De(Estado.SinConectar);
            if (Json.Texto(cuenta, "result", "account", "type") == "apiKey") return Lectura.De(Estado.SinSuscripcion);
            var r = Json.En(limites, "result", "rateLimits");
            var plan = Json.Texto(r, "planType") ?? Json.Texto(cuenta, "result", "account", "planType");
            var l = new Lectura
            {
                Estado = Estado.NoDisponible, TomadoEn = null,
                Plan = string.IsNullOrEmpty(plan) || plan == "unknown" ? null : char.ToUpperInvariant(plan[0]) + plan.Substring(1)
            };
            foreach (var k in new[] { "primary", "secondary" })
            {
                var u = Json.Numero(r, k, "usedPercent");
                if (!u.HasValue) continue;
                var min = Json.Numero(r, k, "windowDurationMins");
                var fin = Json.Numero(r, k, "resetsAt");
                var m = new Medidor { Id = k, Usado = Medidas.Limitar(u.Value), Reinicio = fin.HasValue ? Fechas.DesdeUnix(fin.Value) : (DateTimeOffset?)null };
                Nombrar(m, min); l.Medidores.Add(m);
            }
            if (l.Medidores.Count > 0) { l.Estado = Estado.Ok; l.TomadoEn = DateTimeOffset.UtcNow; }
            return l;
        }

        static void Nombrar(Medidor x, double? min)
        {
            if (!min.HasValue) { x.Poner("Limit", "Límite", "Lim", "Lím"); return; }
            int m = (int)min.Value;
            double d = Math.Round(m / 1440.0), h = Math.Round(m / 60.0);
            if (m >= 10000 && m <= 10160) x.Poner("Week", "Semana", "Wk", "Sem");
            else if (m >= 40000 && m <= 45000) x.Poner("Month", "Mes", "Mo", "Mes");
            else if (m >= 1440) x.Poner(d + "-day window", "Ventana de " + d + " días", d + " d", d + " d");
            else if (m >= 60) x.Poner(h + "-hour session", "Sesión de " + h + " horas", h + " h", h + " h");
            else x.Poner(m + "-min window", "Ventana de " + m + " min", m + " min", m + " min");
        }
    }
}
