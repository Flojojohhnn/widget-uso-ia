using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;

namespace UsoIA.Core
{
    /// <summary>
    /// Lee el uso de la suscripción pidiéndoselo al Claude Code oficial, sin modificarlo:
    ///   claude -p "/usage" --output-format stream-json
    /// Es un comando local: no manda ningún mensaje al modelo ni gasta tokens.
    /// El widget no lee, no guarda y no transmite credenciales; la sesión la maneja Claude Code.
    /// </summary>
    public sealed class FuenteClaude
    {
        public string RutaManual;
        public string PathExtra;
        public string Carpeta;
        public bool TuvoSesion;
        public Func<bool> HayInternet = () => true;
        public int EsperaMs = 60000;

        public string Ubicar()
        {
            var u = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
            var ad = Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData);
            var la = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
            if (Procesos.EsWindows)
                return Procesos.Buscar(new[] {
                    RutaManual,
                    Path.Combine(u, ".local", "bin", "claude.exe"),
                    Path.Combine(la, "Microsoft", "WinGet", "Links", "claude.exe"),
                    Path.Combine(ad, "npm", "claude.cmd") }, new[] { "claude.exe", "claude.cmd" }, PathExtra);
            return Procesos.Buscar(new[] { RutaManual }, new[] { "claude" }, PathExtra);
        }

        Salida Correr(string exe, int ms, params string[] args)
        {
            var psi = Procesos.Preparar(exe, args, Carpeta);
            var env = psi.EnvironmentVariables;
            // Con una clave de API en el entorno, Claude Code no usaría la suscripción.
            foreach (var k in new[] { "ANTHROPIC_API_KEY", "ANTHROPIC_AUTH_TOKEN", "CLAUDECODE" })
                if (env.ContainsKey(k)) env.Remove(k);
            env["DISABLE_TELEMETRY"] = "1";
            env["DISABLE_ERROR_REPORTING"] = "1";
            return Procesos.Correr(psi, ms);
        }

        public Lectura Leer()
        {
            var exe = Ubicar();
            if (exe == null) return Lectura.De(Estado.NoInstalado);
            var antes = DateTimeOffset.UtcNow;
            var basicos = new List<string> { "-p", "/usage", "--output-format", "stream-json", "--verbose", "--no-session-persistence" };
            var conSeguro = new List<string>(basicos) { "--safe-mode" };
            var s = Correr(exe, EsperaMs, conSeguro.ToArray());
            if (s.Codigo != 0 && s.Errores.IndexOf("unknown option", StringComparison.OrdinalIgnoreCase) >= 0)
                s = Correr(exe, EsperaMs, basicos.ToArray());

            bool conSesion;
            var l = Interpretar(s.Texto, DateTimeOffset.Now, out conSesion);
            if (l.Estado == Estado.Ok)
            {
                TuvoSesion = true;
                l.TomadoEn = HoraReal(antes) ?? DateTimeOffset.UtcNow;
                if (planVisto == null) Sesion(exe);
                l.Plan = planVisto;
                return l;
            }

            // Sin porcentajes: se pregunta por la sesión para poder explicar por qué.
            var ses = Sesion(exe);
            if (ses.Estado == Estado.SinConectar) return Lectura.De(TuvoSesion ? Estado.Vencido : Estado.SinConectar);
            if (ses.Estado == Estado.SinSuscripcion) return ses;
            if (ses.Estado == Estado.Ok || conSesion)
            {
                TuvoSesion = true;
                return new Lectura { Estado = HayInternet() ? Estado.NoDisponible : Estado.SinInternet, Plan = ses.Plan };
            }
            return Lectura.De(HayInternet() ? Estado.Error : Estado.SinInternet);
        }

        string planVisto;

        /// <summary>claude auth status: consulta local, sin red.</summary>
        public Lectura Sesion(string exe)
        {
            if (exe == null) return Lectura.De(Estado.NoInstalado);
            var l = InterpretarSesion(Correr(exe, 30000, "auth", "status").Texto);
            if (l.Plan != null) planVisto = l.Plan;
            return l;
        }

        public static Lectura InterpretarSesion(string texto)
        {
            object o;
            int a = (texto ?? "").IndexOf('{'), b = (texto ?? "").LastIndexOf('}');
            if (a < 0 || b < a || !Json.Intentar(texto.Substring(a, b - a + 1), out o)) return Lectura.De(Estado.Error);
            var dentro = Json.Logico(o, "loggedIn");
            if (dentro == false) return Lectura.De(Estado.SinConectar);
            if (dentro != true) return Lectura.De(Estado.Error);
            var metodo = Json.Texto(o, "authMethod") ?? "";
            if (metodo.StartsWith("api_key", StringComparison.Ordinal) || metodo == "third_party") return Lectura.De(Estado.SinSuscripcion);
            return new Lectura { Estado = Estado.Ok, Plan = NombrePlan(Json.Texto(o, "subscriptionType")) };
        }

        static string NombrePlan(string p)
        {
            if (string.IsNullOrEmpty(p)) return null;
            return char.ToUpperInvariant(p[0]) + p.Substring(1);
        }

        /// <summary>
        /// Claude Code puede contestar con el último dato que guardó (hasta una hora). Para no mostrarlo como
        /// nuevo, se busca la hora de esa consulta en su archivo de estado. Es lo único que se lee de ahí:
        /// ese archivo no es el de credenciales.
        /// </summary>
        DateTimeOffset? HoraReal(DateTimeOffset antes)
        {
            try
            {
                var dir = Environment.GetEnvironmentVariable("CLAUDE_CONFIG_DIR");
                var f = !string.IsNullOrEmpty(dir) ? Path.Combine(dir, ".claude.json")
                    : Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), ".claude.json");
                if (!File.Exists(f)) return null;
                string t;
                using (var fs = new FileStream(f, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
                using (var r = new StreamReader(fs)) t = r.ReadToEnd();
                return HoraDeCache(t, DateTimeOffset.UtcNow);
            }
            catch (Exception) { return null; }
        }

        public static DateTimeOffset? HoraDeCache(string t, DateTimeOffset ahora)
        {
            var m = Regex.Match(t ?? "", "\"cachedUsageUtilization\"\\s*:\\s*\\{\\s*\"fetchedAtMs\"\\s*:\\s*(\\d{10,16})");
            if (!m.Success) return null;
            var h = Fechas.DesdeUnix(double.Parse(m.Groups[1].Value, CultureInfo.InvariantCulture) / 1000.0);
            return h > ahora.AddMinutes(1) || h < ahora.AddHours(-24) ? (DateTimeOffset?)null : h;
        }

        /// <summary>Interpreta la salida de /usage. Si no hay porcentajes, el estado queda en NoDisponible.</summary>
        public static Lectura Interpretar(string salida, DateTimeOffset ahora, out bool conSesion)
        {
            conSesion = false;
            string texto = null; object informe = null;
            foreach (var linea in (salida ?? "").Split('\n'))
            {
                var t = linea.Trim(); object o;
                if (t.Length == 0 || t[0] != '{' || !Json.Intentar(t, out o)) continue;
                var tipo = Json.Texto(o, "type");
                if (tipo == "assistant")
                {
                    var i = Json.En(o, "usage_report");
                    if (i != null) informe = i;
                    foreach (var c in Json.Lista(Json.En(o, "message", "content")) ?? new List<object>())
                        texto = Json.Texto(c, "text") ?? texto;
                }
                else if (tipo == "result") texto = Json.Texto(o, "result") ?? texto;
            }
            var l = new Lectura { Estado = Estado.NoDisponible };
            conSesion = informe != null || (texto != null && texto.IndexOf("using your subscription", StringComparison.OrdinalIgnoreCase) >= 0);

            foreach (var x in Json.Lista(Json.En(informe, "rate_limits", "limits")) ?? new List<object>())
            {
                var p = Json.Numero(x, "percent");
                if (!p.HasValue) continue;
                var tipo = Json.Texto(x, "kind") ?? "";
                var alcance = Json.Texto(x, "scope", "model", "display_name") ?? Json.Texto(x, "scope", "surface", "display_name");
                l.Medidores.Add(Crear(tipo, Json.Texto(x, "group"), alcance, p.Value, Fechas.Iso(Json.Texto(x, "resets_at"))));
            }
            // Versiones anteriores de Claude Code solo devuelven el texto.
            if (l.Medidores.Count == 0 && texto != null) DesdeTexto(texto, ahora, l);
            if (l.Medidores.Count > 0) { l.Estado = Estado.Ok; conSesion = true; }
            return l;
        }

        static Medidor Crear(string tipo, string grupo, string alcance, double usado, DateTimeOffset? reinicio)
        {
            var m = new Medidor { Id = tipo + (alcance == null ? "" : ":" + alcance), Usado = Medidas.Limitar(usado), Reinicio = reinicio };
            if (tipo == "session" || (grupo == "session" && alcance == null)) return m.Poner("5-hour session", "Sesión de 5 horas", "5 h", "5 h");
            if (alcance != null) return grupo == "session" ? m.Poner("Session, " + alcance, "Sesión, " + alcance, alcance, alcance) : m.Poner("Week, " + alcance, "Semana, " + alcance, alcance, alcance);
            if (tipo == "weekly_all" || grupo == "weekly") return m.Poner("Week", "Semana", "Wk", "Sem");
            var n = tipo.Replace('_', ' ');
            return tipo.Length > 0 ? m.Poner(n, n, n, n) : m.Poner("Limit", "Límite", "Limit", "Límite");
        }

        static readonly Regex Renglon = new Regex(@"^\s*Current (session|week)(?: \(([^)]*)\))?:\s*(\d+(?:\.\d+)?)% used(?:.*?resets\s+(.+?))?\s*$",
            RegexOptions.IgnoreCase | RegexOptions.Multiline);

        static void DesdeTexto(string t, DateTimeOffset ahora, Lectura l)
        {
            foreach (Match m in Renglon.Matches(t.Replace("\r", "")))
            {
                bool ses = m.Groups[1].Value.ToLowerInvariant() == "session";
                var a = m.Groups[2].Success ? m.Groups[2].Value.Trim() : null;
                if (a != null && a.StartsWith("all", StringComparison.OrdinalIgnoreCase)) a = null;
                if (a != null) a = Regex.Replace(a, @"\s+only$", "", RegexOptions.IgnoreCase);
                l.Medidores.Add(Crear(ses ? "session" : a == null ? "weekly_all" : "weekly_scoped", ses ? "session" : "weekly", a,
                    double.Parse(m.Groups[3].Value, CultureInfo.InvariantCulture),
                    m.Groups[4].Success ? FechaTexto(m.Groups[4].Value, ahora) : null));
            }
        }

        /// <summary>"Dec 22, 11:23pm (America/Argentina/Mendoza)", "11pm", "Dec 26, 5am (UTC)": hora local salvo UTC.</summary>
        public static DateTimeOffset? FechaTexto(string s, DateTimeOffset ahora)
        {
            var m = Regex.Match(s, @"^(?:([A-Za-z]{3})[a-z]* (\d{1,2})(?:,| at)\s*)?(\d{1,2})(?::(\d{2}))?\s*(am|pm)(?:\s*\(([^)]+)\))?$", RegexOptions.IgnoreCase);
            if (!m.Success) return null;
            var zona = m.Groups[6].Success ? m.Groups[6].Value : "";
            bool utc = zona == "UTC" || zona == "Etc/UTC" || zona == "GMT";
            var a = utc ? ahora.ToUniversalTime() : ahora.ToLocalTime();
            int h = int.Parse(m.Groups[3].Value) % 12 + (m.Groups[5].Value.ToLowerInvariant() == "pm" ? 12 : 0);
            int min = m.Groups[4].Success ? int.Parse(m.Groups[4].Value) : 0;
            if (min > 59) return null;
            try
            {
                DateTime d;
                if (m.Groups[1].Success)
                {
                    int mes = Array.IndexOf(new[] { "jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec" }, m.Groups[1].Value.ToLowerInvariant()) + 1;
                    if (mes == 0) return null;
                    d = new DateTime(a.Year, mes, int.Parse(m.Groups[2].Value), h, min, 0);
                    if ((d - a.DateTime).TotalDays < -180) d = d.AddYears(1);
                }
                else
                {
                    d = a.Date.AddHours(h).AddMinutes(min);
                    if (d < a.DateTime.AddMinutes(-1)) d = d.AddDays(1);
                }
                return utc ? new DateTimeOffset(d, TimeSpan.Zero) : new DateTimeOffset(DateTime.SpecifyKind(d, DateTimeKind.Local));
            }
            catch (ArgumentException) { return null; }
        }
    }
}
