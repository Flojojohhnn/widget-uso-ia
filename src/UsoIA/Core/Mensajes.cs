using System;
using static UsoIA.Core.Idioma;

namespace UsoIA.Core
{
    public static class Mensajes
    {
        public static string Titulo(Estado e, bool claude)
        {
            string prog = claude ? "Claude Code" : "Codex", quien = claude ? "Claude" : "OpenAI";
            switch (e)
            {
                case Estado.Cargando: return T("Checking usage…", "Consultando el uso…");
                case Estado.NoInstalado: return T(prog + " isn't installed", "Falta instalar " + prog);
                case Estado.SinConectar: return T("Not connected", "Sin conectar");
                case Estado.Vencido: return T("Your session expired", "Se venció la sesión");
                case Estado.SinInternet: return T("No internet", "Sin internet");
                case Estado.NoDisponible: return T(quien + " didn't send the data", quien + " no pasó el dato");
                case Estado.SinSuscripcion: return T("Not using your subscription", "No está usando tu suscripción");
                case Estado.Error: return T("Couldn't read usage", "No pude leer el uso");
                default: return "";
            }
        }

        public static string Detalle(Estado e, bool claude)
        {
            string prog = claude ? "Claude Code" : "Codex";
            switch (e)
            {
                case Estado.NoInstalado: return T("The widget gets its data from " + prog + ", the official app.", "El widget le pide el dato a " + prog + ", el programa oficial.");
                case Estado.SinConectar: return T("Sign in with your account once and you're set.", "Entrá con tu cuenta una vez y listo.");
                case Estado.Vencido: return T("Sign in again to see your usage.", "Volvé a entrar con tu cuenta para ver el uso.");
                case Estado.SinInternet: return T("I'll try again once you're back online.", "Vuelvo a probar solo cuando haya conexión.");
                case Estado.NoDisponible: return T("I'll try again in a few minutes.", "Vuelvo a probar solo en unos minutos.");
                case Estado.SinSuscripcion: return T(prog + " is using an API key. Sign in again with your account.", prog + " entró con una clave de API. Volvé a entrar con tu cuenta.");
                case Estado.Error: return T(prog + " gave an unexpected answer. I'll try again.", prog + " no contestó como esperaba. Vuelvo a probar solo.");
                default: return "";
            }
        }

        public static string Boton(Estado e)
        {
            switch (e)
            {
                case Estado.NoInstalado: return T("Install", "Instalar");
                case Estado.SinConectar: return T("Connect", "Conectar");
                case Estado.Vencido: case Estado.SinSuscripcion: return T("Sign in again", "Entrar de nuevo");
                default: return null;
            }
        }

        public static string Renovacion(Medidor m, DateTimeOffset ahora)
        {
            if (!m.Reinicio.HasValue) return m.Usado <= 0 ? T("Not used yet", "Sin uso todavía") : T("No reset time", "Sin hora de renovación");
            if (m.Renovado(ahora)) return T("Already reset, waiting for new data", "Ya se renovó, esperando el dato nuevo");
            return T("Resets ", "Se renueva ") + Fechas.Cuando(m.Reinicio.Value, ahora) + T(", in ", ", en ") + Fechas.Falta(m.Reinicio.Value - ahora);
        }

        public static string Pie(Lectura l, DateTimeOffset ahora, int intervaloMin)
        {
            if (!l.HayDatos) return "";
            var h = Fechas.Cuando(l.TomadoEn.Value.AddSeconds(-30), ahora, true);
            if (l.Estado == Estado.Ok && !l.Viejo(ahora, intervaloMin)) return T("Updated ", "Actualizado ") + h;
            if (l.Estado == Estado.Ok || l.Estado == Estado.Cargando) return T("Old data, from ", "Dato viejo, de ") + h;
            bool sinDato = l.Estado == Estado.NoDisponible || l.Estado == Estado.Error;
            return (sinDato ? T("No new data", "Sin dato nuevo") : Titulo(l.Estado, true)) + T(". Last: ", ". Último: ") + h;
        }

        /// <summary>"63% left", "queda 63 %".</summary>
        public static string Porcentaje(int v, bool libre)
        {
            return T(v + "% " + Resto(libre), Resto(libre) + " " + v + " %");
        }

        public static string Resto(bool libre) { return libre ? T("left", "queda") : T("used", "usado"); }
    }
}
