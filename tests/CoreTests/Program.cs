using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using UsoIA.Core;

static class Pruebas
{
    static int mal, bien;
    static void Es(object esperado, object real, string que)
    {
        if (Equals(esperado, real)) { bien++; return; }
        mal++; Console.WriteLine("FALLA  " + que + ": esperaba <" + esperado + ">, dio <" + real + ">");
    }

    static string Linea(string limites, string texto = "You are currently using your subscription to power your Claude Code usage")
    {
        return "{\"type\":\"system\",\"subtype\":\"init\"}\nbasura que no es json\n{\"type\":\"assistant\",\"message\":{\"content\":[{\"type\":\"text\",\"text\":" +
            Json.Escribir(texto) + "}]}" + (limites == null ? "" : ",\"usage_report\":{\"session\":{},\"rate_limits\":" + limites + "}") + "}\n{\"type\":\"result\",\"result\":" + Json.Escribir(texto) + "}\n";
    }

    static int Main(string[] a)
    {
        if (a.Length > 0 && a[0] == "leer") return Leer(a);
        var ahora = new DateTimeOffset(2026, 12, 22, 21, 0, 0, TimeSpan.Zero);
        bool ses;

        Idioma.Ingles = false;
        // Informe estructurado
        var l = FuenteClaude.Interpretar(Linea("{\"limits\":[" +
            "{\"kind\":\"session\",\"group\":\"session\",\"percent\":37,\"resets_at\":\"2026-12-22T23:23:29.170Z\",\"scope\":null}," +
            "{\"kind\":\"weekly_all\",\"group\":\"weekly\",\"percent\":61.4,\"resets_at\":\"2026-12-26T04:59:29Z\"}," +
            "{\"kind\":\"weekly_scoped\",\"group\":\"weekly\",\"percent\":120,\"resets_at\":null,\"scope\":{\"model\":{\"display_name\":\"Fable\"}}}," +
            "{\"kind\":\"team_daily\",\"group\":\"otro\",\"percent\":5,\"resets_at\":null}," +
            "{\"kind\":\"roto\",\"percent\":null}]}"), ahora, out ses);
        Es(Estado.Ok, l.Estado, "estado con informe"); Es(4, l.Medidores.Count, "cantidad, sin inventar el que vino sin número");
        Es("Sesión de 5 horas", l.Medidores[0].Nombre, "nombre sesión"); Es(37.0, l.Medidores[0].Usado, "usado sesión");
        Es("Semana", l.Medidores[1].Nombre, "nombre semana"); Es(39, Medidas.Mostrar(l.Medidores[1], true), "queda semana");
        Es("Semana, Fable", l.Medidores[2].Nombre, "semana por modelo"); Es(100.0, l.Medidores[2].Usado, "tope 100");
        Es("team daily", l.Medidores[3].Nombre, "tipo desconocido se muestra igual"); Es(true, ses, "hay sesión");

        // Con sesión pero sin datos: nunca se inventa un 0 %
        l = FuenteClaude.Interpretar(Linea("null"), ahora, out ses);
        Es(Estado.NoDisponible, l.Estado, "limits null"); Es(0, l.Medidores.Count, "sin barras"); Es(true, ses, "sesión aunque no haya datos");
        l = FuenteClaude.Interpretar(Linea("{\"limits\":[]}"), ahora, out ses); Es(Estado.NoDisponible, l.Estado, "lista vacía");
        l = FuenteClaude.Interpretar(Linea(null, "Estimated cost: $0.0000\nUsage: 0 input"), ahora, out ses);
        Es(Estado.NoDisponible, l.Estado, "sin sesión"); Es(false, ses, "texto sin suscripción");
        foreach (var basura in new[] { null, "", "{", "Error: algo", "[]", "{\"type\":\"assistant\"}", "{\"type\":\"assistant\",\"message\":[1],\"usage_report\":3}" })
            Es(0, FuenteClaude.Interpretar(basura, ahora, out ses).Medidores.Count, "salida rota: " + basura);

        // Texto de versiones viejas
        l = FuenteClaude.Interpretar(Linea(null, "You are currently using your subscription to power your Claude Code usage\n\nCurrent session: 37% used · resets Dec 22, 11:23pm (UTC)\nCurrent week (all models): 61% used · resets Dec 26, 4:59am (UTC)\nCurrent week (Sonnet only): 0% used"), ahora, out ses);
        Es(3, l.Medidores.Count, "tres renglones de texto"); Es(new DateTimeOffset(2026, 12, 22, 23, 23, 0, TimeSpan.Zero), l.Medidores[0].Reinicio, "hora del texto");
        Es("Semana, Sonnet", l.Medidores[2].Nombre, "modelo del texto"); Es(null, l.Medidores[2].Reinicio, "sin hora");
        Es(new DateTimeOffset(2026, 12, 23, 1, 0, 0, TimeSpan.Zero), FuenteClaude.FechaTexto("1am (UTC)", ahora), "solo hora, pasa a mañana");
        Es(new DateTimeOffset(2027, 1, 2, 17, 0, 0, TimeSpan.Zero), FuenteClaude.FechaTexto("Jan 2, 5pm (UTC)", ahora), "cambia de año");
        Es(null, FuenteClaude.FechaTexto("pronto", ahora), "fecha ilegible");

        // Sesión
        Es(Estado.SinConectar, FuenteClaude.InterpretarSesion("{\"loggedIn\": false,\"authMethod\":\"none\"}").Estado, "sin conectar");
        Es(Estado.SinSuscripcion, FuenteClaude.InterpretarSesion("{\"loggedIn\": true,\"authMethod\":\"api_key\"}").Estado, "clave de API");
        Es("Pro", FuenteClaude.InterpretarSesion("aviso\n{\"loggedIn\": true,\"authMethod\":\"claude.ai\",\"subscriptionType\":\"pro\"}").Plan, "plan");
        Es(Estado.Error, FuenteClaude.InterpretarSesion("").Estado, "sin respuesta");

        // Hora real del dato guardado por Claude Code
        long ms = ahora.AddMinutes(-40).ToUnixTimeMilliseconds();
        Es(ahora.AddMinutes(-40), FuenteClaude.HoraDeCache("{\"a\":1,\"cachedUsageUtilization\":{\"fetchedAtMs\":" + ms + ",\"utilization\":{}}}", ahora), "hora de cache");
        Es(null, FuenteClaude.HoraDeCache("{}", ahora), "sin cache"); Es(null, FuenteClaude.HoraDeCache("{\"cachedUsageUtilization\":{\"fetchedAtMs\":99999999999999}}", ahora), "hora futura");

        // Codex
        Func<string, object> J = Json.Leer;
        l = FuenteCodex.Interpretar(J("{\"id\":2,\"result\":{\"account\":{\"type\":\"chatgpt\",\"planType\":\"plus\"}}}"),
            J("{\"id\":3,\"result\":{\"rateLimits\":{\"primary\":{\"usedPercent\":12,\"windowDurationMins\":300,\"resetsAt\":1797980000},\"secondary\":{\"usedPercent\":70,\"windowDurationMins\":10080,\"resetsAt\":1798400000},\"planType\":\"plus\"}}}"));
        Es(Estado.Ok, l.Estado, "codex ok"); Es("Plus", l.Plan, "codex plan"); Es("Sesión de 5 horas", l.Medidores[0].Nombre, "codex 5 h"); Es("Semana", l.Medidores[1].Nombre, "codex semana");
        l = FuenteCodex.Interpretar(J("{\"id\":2,\"result\":{\"account\":null,\"requiresOpenaiAuth\":true}}"), J("{\"id\":3,\"error\":{\"code\":-32600}}"));
        Es(Estado.SinConectar, l.Estado, "codex sin sesión");
        l = FuenteCodex.Interpretar(J("{\"id\":2,\"result\":{\"account\":{\"type\":\"chatgpt\"}}}"), J("{\"id\":3,\"error\":{\"code\":1}}"));
        Es(Estado.NoDisponible, l.Estado, "codex falla el dato"); Es(0, l.Medidores.Count, "codex no inventa");

        // Redondeo, combinación, vejez, renovación
        Es(1, Medidas.Entero(0.2), "0,2 no es 0"); Es(99, Medidas.Entero(99.7), "99,7 no es 100"); Es(100, Medidas.Entero(100), "100"); Es(0, Medidas.Entero(0), "0");
        var bueno = new Lectura { Estado = Estado.Ok, TomadoEn = ahora.AddMinutes(-30), Medidores = { new Medidor { Usado = 40, Reinicio = ahora.AddMinutes(10) } } };
        l = Lectura.Combinar(bueno, Lectura.De(Estado.SinInternet));
        Es(true, l.HayDatos, "sin internet conserva el dato"); Es(bueno.TomadoEn, l.TomadoEn, "con su hora original"); Es(Estado.SinInternet, l.Estado, "y dice por qué");
        Es(false, Lectura.Combinar(bueno, Lectura.De(Estado.Vencido)).HayDatos, "sesión vencida borra el dato");
        Es(true, bueno.Viejo(ahora, 5), "30 min es viejo"); Es(false, bueno.Viejo(ahora.AddMinutes(-20), 5), "10 min no");
        Es(true, bueno.Medidores[0].Renovado(ahora.AddMinutes(11)), "renovado"); Es(false, bueno.Medidores[0].Renovado(ahora), "todavía no");
        Es("2 h 24 min", Fechas.Falta(TimeSpan.FromMinutes(144)), "falta"); Es("3 días 8 h", Fechas.Falta(TimeSpan.FromHours(80)), "falta días"); Es("1 día", Fechas.Falta(TimeSpan.FromHours(24)), "un día");
        var ida = Lectura.DeJson(Json.Leer(Json.Escribir(bueno.AJson()))); Es(bueno.TomadoEn, ida.TomadoEn, "guardar y leer"); Es(40.0, ida.Medidores[0].Usado, "guardar y leer %");
        Es("a\"\\\n\u00e1", Json.Leer(Json.Escribir("a\"\\\n\u00e1")), "json ida y vuelta");

        // Inglés: mismos datos, otros textos
        CultureInfo.CurrentCulture = new CultureInfo("en-US");
        Func<int, int, int, int, DateTimeOffset> local = (d, h, m, s) => new DateTimeOffset(new DateTime(2026, 12, d, h, m, s, DateTimeKind.Local));
        var hoy = local(22, 18, 0, 0);
        l = FuenteClaude.Interpretar(Linea("{\"limits\":[{\"kind\":\"session\",\"percent\":37},{\"kind\":\"weekly_all\",\"percent\":61},{\"kind\":\"weekly_scoped\",\"percent\":5,\"scope\":{\"model\":{\"display_name\":\"Fable\"}}}]}"), ahora, out ses);
        l.TomadoEn = ahora; l = Lectura.DeJson(Json.Leer(Json.Escribir(l.AJson())));
        Es("Sesión de 5 horas/Semana/Semana, Fable/Sem", string.Join("/", l.Medidores.Select(x => x.Nombre)) + "/" + l.Medidores[1].Corto, "nombres guardados, en español");
        Es("mañana 05:00", Fechas.Cuando(local(23, 4, 59, 59), hoy), "mañana"); Es("sáb 26 a las 04:59", Fechas.Cuando(local(26, 4, 59, 0), hoy), "otro día");
        Es("queda 63 %", Mensajes.Porcentaje(63, true), "porcentaje");
        Idioma.Ingles = true;
        Es("5-hour session/Week/Week, Fable/Wk", string.Join("/", l.Medidores.Select(x => x.Nombre)) + "/" + l.Medidores[1].Corto, "los mismos, en inglés");
        Es("today at 8:23 PM", Fechas.Cuando(local(22, 20, 23, 0), hoy), "today"); Es("tomorrow at 5:00 AM", Fechas.Cuando(local(23, 4, 59, 59), hoy), "tomorrow");
        Es("yesterday at 12:05 AM", Fechas.Cuando(local(21, 0, 5, 0), hoy), "yesterday"); Es("Sat 26 at 4:59 AM", Fechas.Cuando(local(26, 4, 59, 0), hoy), "weekday");
        CultureInfo.CurrentCulture = new CultureInfo("de-DE"); Es("today at 20:23", Fechas.Cuando(local(22, 20, 23, 0), hoy), "24 horas si Windows lo usa");
        Es("3 days 8 h", Fechas.Falta(TimeSpan.FromHours(80)), "days"); Es("1 day", Fechas.Falta(TimeSpan.FromHours(24)), "day"); Es("63% left", Mensajes.Porcentaje(63, true), "percent");
        var en = new Lectura { Estado = Estado.Ok, TomadoEn = local(22, 17, 58, 0), Medidores = { new Medidor { Usado = 40, Reinicio = local(22, 20, 24, 0) } } };
        Es("Updated 17:58", Mensajes.Pie(en, hoy, 5), "footer"); Es("Resets today at 20:24, in 2 h 24 min", Mensajes.Renovacion(en.Medidores[0], hoy), "reset");
        en.Estado = Estado.NoDisponible; Es("No new data. Last: 17:58", Mensajes.Pie(en, hoy, 5), "footer sin dato");
        foreach (Estado e in Enum.GetValues(typeof(Estado))) foreach (var cl in new[] { true, false })
        {
            Idioma.Ingles = true; var i = new[] { Mensajes.Titulo(e, cl), Mensajes.Detalle(e, cl), Mensajes.Boton(e) };
            Idioma.Ingles = false; var c = new[] { Mensajes.Titulo(e, cl), Mensajes.Detalle(e, cl), Mensajes.Boton(e) };
            for (int n = 0; n < 3; n++) Es(string.IsNullOrEmpty(c[n]), string.IsNullOrEmpty(i[n]) || i[n] == c[n], "texto en los dos idiomas: " + e + " " + n);
        }

        Console.WriteLine(bien + " bien, " + mal + " mal");
        return mal == 0 ? 0 : 1;
    }

    /// <summary>leer claude|codex [ruta]: consulta de verdad y muestra solo estado y porcentajes.</summary>
    static int Leer(string[] a)
    {
        Lectura l;
        Func<bool> red = () => Environment.GetEnvironmentVariable("SIN_RED") == null;
        if (a[1] == "codex") l = new FuenteCodex { RutaManual = a.Length > 2 ? a[2] : null, HayInternet = red }.Leer();
        else l = new FuenteClaude { RutaManual = a.Length > 2 ? a[2] : null, HayInternet = red, TuvoSesion = Environment.GetEnvironmentVariable("TUVO") != null }.Leer();
        Console.WriteLine("ESTADO " + l.Estado + " plan=" + l.Plan + " edadMin=" + (l.TomadoEn.HasValue ? ((int)(DateTimeOffset.Now - l.TomadoEn.Value).TotalMinutes).ToString() : "-"));
        foreach (var m in l.Medidores) Console.WriteLine("  " + m.Nombre + " | usado " + Medidas.Mostrar(m, false) + " | queda " + Medidas.Mostrar(m, true) + " | " + Mensajes.Renovacion(m, DateTimeOffset.Now));
        Console.WriteLine("  pie: " + Mensajes.Pie(l, DateTimeOffset.Now, 5) + " / " + Mensajes.Titulo(l.Estado, true));
        return 0;
    }
}
