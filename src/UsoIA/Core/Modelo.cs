using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using static UsoIA.Core.Idioma;

namespace UsoIA.Core
{
    public enum Estado
    {
        Cargando,
        Ok,
        /// <summary>No está el programa oficial (Claude Code / Codex).</summary>
        NoInstalado,
        SinConectar,
        /// <summary>Había una sesión y el proveedor la dio por terminada.</summary>
        Vencido,
        SinInternet,
        /// <summary>Hay sesión e internet, pero el proveedor no devolvió el dato.</summary>
        NoDisponible,
        /// <summary>La sesión usa una clave de API: no hay límites de suscripción para mostrar.</summary>
        SinSuscripcion,
        Error
    }

    /// <summary>Una barra: porcentaje usado de una ventana de tiempo y cuándo se renueva.</summary>
    public sealed class Medidor
    {
        public string Id;
        /// <summary>El nombre va en los dos idiomas: así un dato guardado se lee bien aunque después se cambie.</summary>
        public string NombreEs, NombreEn, CortoEs, CortoEn;
        public Medidor Poner(string en, string es, string cortoEn, string cortoEs) { NombreEn = en; NombreEs = es; CortoEn = cortoEn; CortoEs = cortoEs; return this; }
        public string Nombre { get { return T(NombreEn ?? NombreEs, NombreEs); } }
        public string Corto { get { return T(CortoEn ?? CortoEs, CortoEs); } }
        /// <summary>0 a 100, tal como lo informa el proveedor.</summary>
        public double Usado;
        public DateTimeOffset? Reinicio;

        public double Libre { get { return 100 - Usado; } }

        /// <summary>La ventana ya se renovó después de tomar el dato: el porcentaje guardado no vale más.</summary>
        public bool Renovado(DateTimeOffset ahora) { return Reinicio.HasValue && Reinicio.Value <= ahora; }
    }

    public sealed class Lectura
    {
        public Estado Estado = Estado.Cargando;
        public List<Medidor> Medidores = new List<Medidor>();
        /// <summary>Cuándo se tomaron los porcentajes (no cuándo falló el último intento).</summary>
        public DateTimeOffset? TomadoEn;
        public string Plan;

        public bool HayDatos { get { return Medidores.Count > 0 && TomadoEn.HasValue; } }

        public static Lectura De(Estado e) { return new Lectura { Estado = e }; }

        /// <summary>
        /// Combina el intento nuevo con el último dato bueno. Si el fallo es pasajero se conserva el dato
        /// anterior con su hora real; si la cuenta ya no está conectada, se descarta.
        /// </summary>
        public static Lectura Combinar(Lectura anterior, Lectura nueva)
        {
            if (nueva.Estado == Estado.Ok || anterior == null || !anterior.HayDatos) return nueva;
            bool pasajero = nueva.Estado == Estado.SinInternet || nueva.Estado == Estado.NoDisponible
                || nueva.Estado == Estado.Error || nueva.Estado == Estado.Cargando;
            if (!pasajero) return nueva;
            return new Lectura
            {
                Estado = nueva.Estado,
                Medidores = anterior.Medidores,
                TomadoEn = anterior.TomadoEn,
                Plan = nueva.Plan ?? anterior.Plan
            };
        }

        /// <summary>El dato tiene más de lo razonable para el intervalo de actualización elegido.</summary>
        public bool Viejo(DateTimeOffset ahora, int intervaloMin)
        {
            if (!TomadoEn.HasValue) return false;
            return (ahora - TomadoEn.Value).TotalMinutes > Math.Max(20, intervaloMin * 2.5);
        }

        public Dictionary<string, object> AJson()
        {
            return new Dictionary<string, object>
            {
                { "plan", Plan },
                { "tomado", TomadoEn.HasValue ? TomadoEn.Value.ToString("o", CultureInfo.InvariantCulture) : null },
                { "medidores", Medidores.Select(m => (object)new Dictionary<string, object> {
                    { "id", m.Id }, { "nombre", m.NombreEs }, { "corto", m.CortoEs }, { "nombreEn", m.NombreEn }, { "cortoEn", m.CortoEn }, { "usado", m.Usado },
                    { "reinicio", m.Reinicio.HasValue ? m.Reinicio.Value.ToString("o", CultureInfo.InvariantCulture) : null } }).ToList() }
            };
        }

        public static Lectura DeJson(object o)
        {
            var l = new Lectura { Estado = Estado.Cargando, Plan = Json.Texto(o, "plan"), TomadoEn = Fechas.Iso(Json.Texto(o, "tomado")) };
            foreach (var x in Json.Lista(Json.En(o, "medidores")) ?? new List<object>())
            {
                var u = Json.Numero(x, "usado");
                if (!u.HasValue) continue;
                l.Medidores.Add(new Medidor
                {
                    Id = Json.Texto(x, "id"), NombreEs = Json.Texto(x, "nombre"), CortoEs = Json.Texto(x, "corto"),
                    NombreEn = Json.Texto(x, "nombreEn"), CortoEn = Json.Texto(x, "cortoEn"),
                    Usado = Medidas.Limitar(u.Value), Reinicio = Fechas.Iso(Json.Texto(x, "reinicio"))
                });
            }
            return l;
        }
    }

    public static class Medidas
    {
        public static double Limitar(double p)
        {
            if (double.IsNaN(p)) return 0;
            return p < 0 ? 0 : p > 100 ? 100 : p;
        }

        /// <summary>Redondeo que nunca muestra 100 % ni 0 % si no es exactamente así.</summary>
        public static int Entero(double p)
        {
            if (p > 0 && p < 1) return 1;
            if (p > 99 && p < 100) return 99;
            return (int)Math.Round(p, MidpointRounding.AwayFromZero);
        }

        /// <summary>Lo que queda y lo usado siempre suman 100.</summary>
        public static int Mostrar(Medidor m, bool libre)
        {
            int u = Entero(m.Usado);
            return libre ? 100 - u : u;
        }
    }

    public static class Fechas
    {
        public static DateTimeOffset? Iso(string s)
        {
            DateTimeOffset d;
            if (string.IsNullOrEmpty(s)) return null;
            return DateTimeOffset.TryParse(s, CultureInfo.InvariantCulture, DateTimeStyles.AssumeUniversal, out d) ? d : (DateTimeOffset?)null;
        }

        public static DateTimeOffset DesdeUnix(double segundos)
        {
            return new DateTimeOffset(1970, 1, 1, 0, 0, 0, TimeSpan.Zero).AddSeconds(segundos);
        }

        /// <summary>En inglés, AM/PM o 24 horas según cómo esté configurado Windows. En español, siempre 24.</summary>
        static string Hora(DateTimeOffset l)
        {
            bool doce = Ingles && !CultureInfo.CurrentCulture.DateTimeFormat.ShortTimePattern.Contains("H");
            return l.ToString(doce ? "h:mm tt" : "HH:mm", CultureInfo.InvariantCulture);
        }

        /// <summary>"hoy 20:23", "mañana 04:59", "sáb 26 a las 04:59" en la hora de la compu.</summary>
        public static string Cuando(DateTimeOffset d, DateTimeOffset ahora, bool sinHoy = false)
        {
            // Se redondea al minuto: 04:59:59 se lee como 05:00.
            var l = d.AddSeconds(30).ToLocalTime(); var a = ahora.ToLocalTime();
            string hora = Hora(l);
            int dias = (l.Date - a.Date).Days;
            if (dias == 0) return sinHoy ? hora : T("today at ", "hoy ") + hora;
            if (dias == 1) return T("tomorrow at ", "mañana ") + hora;
            if (dias == -1) return T("yesterday at ", "ayer ") + hora;
            var sem = T("Sun Mon Tue Wed Thu Fri Sat", "dom lun mar mié jue vie sáb").Split(' ');
            return sem[(int)l.DayOfWeek] + " " + l.Day + T(" at ", " a las ") + hora;
        }

        public static string Falta(TimeSpan t)
        {
            if (t.TotalSeconds <= 0) return T("a moment", "un momento");
            int min = (int)Math.Ceiling(t.TotalMinutes);
            if (min < 60) return min + " min";
            int h = min / 60; min %= 60;
            if (h < 24) return min == 0 ? h + " h" : h + " h " + min + " min";
            int d = h / 24; h %= 24;
            string sd = d == 1 ? T("1 day", "1 día") : d + T(" days", " días");
            return h == 0 ? sd : sd + " " + h + " h";
        }

        public static string FaltaCorta(TimeSpan t)
        {
            if (t.TotalSeconds <= 0) return "ya";
            int min = (int)Math.Ceiling(t.TotalMinutes);
            if (min < 60) return min + "m";
            if (min < 24 * 60) return (min / 60) + "h" + (min % 60).ToString("00");
            return (int)Math.Round(min / 1440.0) + "d";
        }
    }
}
