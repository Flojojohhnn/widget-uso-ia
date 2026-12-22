using System;

namespace UsoIA.Core
{
    public static class Mensajes
    {
        public static string Titulo(Estado e, bool claude)
        {
            string prog = claude ? "Claude Code" : "Codex";
            switch (e)
            {
                case Estado.Cargando: return "Consultando el uso…";
                case Estado.NoInstalado: return "Falta instalar " + prog;
                case Estado.SinConectar: return "Sin conectar";
                case Estado.Vencido: return "Se venció la sesión";
                case Estado.SinInternet: return "Sin internet";
                case Estado.NoDisponible: return claude ? "Claude no pasó el dato" : "OpenAI no pasó el dato";
                case Estado.SinSuscripcion: return "No está usando tu suscripción";
                case Estado.Error: return "No pude leer el uso";
                default: return "";
            }
        }

        public static string Detalle(Estado e, bool claude)
        {
            string prog = claude ? "Claude Code" : "Codex";
            switch (e)
            {
                case Estado.NoInstalado: return "El widget le pide el dato a " + prog + ", el programa oficial.";
                case Estado.SinConectar: return "Entrá con tu cuenta una vez y listo.";
                case Estado.Vencido: return "Volvé a entrar con tu cuenta para ver el uso.";
                case Estado.SinInternet: return "Vuelvo a probar solo cuando haya conexión.";
                case Estado.NoDisponible: return "Vuelvo a probar solo en unos minutos.";
                case Estado.SinSuscripcion: return prog + " entró con una clave de API. Volvé a entrar con tu cuenta.";
                case Estado.Error: return prog + " no contestó como esperaba. Vuelvo a probar solo.";
                default: return "";
            }
        }

        public static string Boton(Estado e)
        {
            switch (e)
            {
                case Estado.NoInstalado: return "Instalar";
                case Estado.SinConectar: return "Conectar";
                case Estado.Vencido: case Estado.SinSuscripcion: return "Entrar de nuevo";
                default: return null;
            }
        }

        public static string Renovacion(Medidor m, DateTimeOffset ahora)
        {
            if (!m.Reinicio.HasValue) return m.Usado <= 0 ? "Sin uso todavía" : "Sin hora de renovación";
            if (m.Renovado(ahora)) return "Ya se renovó, esperando el dato nuevo";
            return "Se renueva " + Fechas.Cuando(m.Reinicio.Value, ahora) + ", en " + Fechas.Falta(m.Reinicio.Value - ahora);
        }

        public static string Pie(Lectura l, DateTimeOffset ahora, int intervaloMin)
        {
            if (!l.HayDatos) return "";
            var h = Fechas.Cuando(l.TomadoEn.Value.AddSeconds(-30), ahora);
            if (h.StartsWith("hoy ", StringComparison.Ordinal)) h = h.Substring(4);
            if (l.Estado == Estado.Ok && !l.Viejo(ahora, intervaloMin)) return "Actualizado " + h;
            if (l.Estado == Estado.Ok || l.Estado == Estado.Cargando) return "Dato viejo, de " + h;
            return Titulo(l.Estado, true).Replace("Claude no pasó el dato", "Sin dato nuevo").Replace("No pude leer el uso", "Sin dato nuevo") + ". Último: " + h;
        }
    }
}
