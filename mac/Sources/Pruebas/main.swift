import Foundation
import Nucleo

// Las mismas comprobaciones que tests/CoreTests (Windows), sobre la lectura en Swift.
var bien = 0, mal = 0
func es<T: Equatable>(_ esperado: T, _ real: T, _ que: String) {
    if esperado == real { bien += 1 } else { mal += 1; print("FALLA  \(que): esperaba <\(esperado)>, dio <\(real)>") }
}
func fecha(_ s: String) -> Date { Fechas.iso(s)! }
let suscripcion = "You are currently using your subscription to power your Claude Code usage"
func linea(_ limites: String?, _ texto: String = suscripcion) -> String {
    let t = Json.escribir(texto)
    return "{\"type\":\"system\",\"subtype\":\"init\"}\nbasura que no es json\n{\"type\":\"assistant\",\"message\":{\"content\":[{\"type\":\"text\",\"text\":\(t)}]}"
        + (limites.map { ",\"usage_report\":{\"session\":{},\"rate_limits\":\($0)}" } ?? "") + "}\n{\"type\":\"result\",\"result\":\(t)}\n"
}

/// leer claude|codex [ruta]: consulta de verdad y muestra solo estado y porcentajes.
func leer(_ a: [String]) {
    let red = { ProcessInfo.processInfo.environment["SIN_RED"] == nil }
    let l: Lectura
    if a[0] == "codex" { let f = FuenteCodex(); f.rutaManual = a.count > 1 ? a[1] : nil; f.hayInternet = red; l = f.leer() }
    else { let f = FuenteClaude(); f.rutaManual = a.count > 1 ? a[1] : nil; f.hayInternet = red; f.tuvoSesion = ProcessInfo.processInfo.environment["TUVO"] != nil; l = f.leer() }
    print("ESTADO \(l.estado.rawValue) plan=\(l.plan ?? "")")
    for m in l.medidores { print("  \(m.nombre) | usado \(Medidas.mostrar(m, libre: false)) | queda \(Medidas.mostrar(m, libre: true)) | \(Mensajes.renovacion(m, Date()))") }
    print("  pie: \(Mensajes.pie(l, Date(), 5)) / \(Mensajes.titulo(l.estado, claude: true))")
}
signal(SIGPIPE, SIG_IGN)
if CommandLine.arguments.count > 2, CommandLine.arguments[1] == "leer" { leer(Array(CommandLine.arguments.dropFirst(2))); exit(0) }

let ahora = fecha("2026-12-22T21:00:00Z")
Idioma.ingles = false

// Informe estructurado
var (l, ses) = FuenteClaude.interpretar(linea("{\"limits\":["
    + "{\"kind\":\"session\",\"group\":\"session\",\"percent\":37,\"resets_at\":\"2026-12-22T23:23:29.170Z\",\"scope\":null},"
    + "{\"kind\":\"weekly_all\",\"group\":\"weekly\",\"percent\":61.4,\"resets_at\":\"2026-12-26T04:59:29.123456+00:00\"},"
    + "{\"kind\":\"weekly_scoped\",\"group\":\"weekly\",\"percent\":120,\"resets_at\":null,\"scope\":{\"model\":{\"display_name\":\"Fable\"}}},"
    + "{\"kind\":\"team_daily\",\"group\":\"otro\",\"percent\":5,\"resets_at\":null},"
    + "{\"kind\":\"si\",\"percent\":true},{\"kind\":\"roto\",\"percent\":null}]}"), ahora)
es(.ok, l.estado, "estado con informe"); es(4, l.medidores.count, "cantidad, sin inventar los que vinieron sin número")
es("Sesión de 5 horas", l.medidores[0].nombre, "nombre sesión"); es(37, l.medidores[0].usado, "usado sesión")
es(fecha("2026-12-22T23:23:29Z"), l.medidores[0].reinicio, "renovación sesión"); es(fecha("2026-12-26T04:59:29Z"), l.medidores[1].reinicio, "renovación con microsegundos")
es("Semana", l.medidores[1].nombre, "nombre semana"); es(39, Medidas.mostrar(l.medidores[1], libre: true), "queda semana")
es("Semana, Fable", l.medidores[2].nombre, "semana por modelo"); es(100, l.medidores[2].usado, "tope 100")
es("team daily", l.medidores[3].nombre, "tipo desconocido se muestra igual"); es(true, ses, "hay sesión")

// Con sesión pero sin datos: nunca se inventa un 0 %
(l, ses) = FuenteClaude.interpretar(linea("null"), ahora)
es(.noDisponible, l.estado, "limits null"); es(0, l.medidores.count, "sin barras"); es(true, ses, "sesión aunque no haya datos")
es(.noDisponible, FuenteClaude.interpretar(linea("{\"limits\":[]}"), ahora).0.estado, "lista vacía")
(l, ses) = FuenteClaude.interpretar(linea(nil, "Estimated cost: $0.0000\nUsage: 0 input"), ahora)
es(.noDisponible, l.estado, "sin sesión"); es(false, ses, "texto sin suscripción")
for basura in ["", "{", "Error: algo", "[]", "{\"type\":\"assistant\"}", "{\"type\":\"assistant\",\"message\":[1],\"usage_report\":3}"] {
    es(0, FuenteClaude.interpretar(basura, ahora).0.medidores.count, "salida rota: " + basura)
}

// Texto de versiones viejas
l = FuenteClaude.interpretar(linea(nil, suscripcion + "\n\nCurrent session: 37% used · resets Dec 22, 11:23pm (UTC)\nCurrent week (all models): 61% used · resets Dec 26, 4:59am (UTC)\nCurrent week (Sonnet only): 0% used"), ahora).0
es(3, l.medidores.count, "tres renglones de texto"); es(fecha("2026-12-22T23:23:00Z"), l.medidores[0].reinicio, "hora del texto")
es("Semana, Sonnet", l.medidores[2].nombre, "modelo del texto"); es(nil, l.medidores[2].reinicio, "sin hora")
es(fecha("2026-12-23T01:00:00Z"), FuenteClaude.fechaTexto("1am (UTC)", ahora), "solo hora, pasa a mañana")
es(fecha("2027-01-02T17:00:00Z"), FuenteClaude.fechaTexto("Jan 2, 5pm (UTC)", ahora), "cambia de año")
es(nil, FuenteClaude.fechaTexto("pronto", ahora), "fecha ilegible"); es(nil, FuenteClaude.fechaTexto("Feb 31, 5pm (UTC)", ahora), "fecha imposible")

// Sesión
es(.sinConectar, FuenteClaude.interpretarSesion("{\"loggedIn\": false,\"authMethod\":\"none\"}").estado, "sin conectar")
es(.sinSuscripcion, FuenteClaude.interpretarSesion("{\"loggedIn\": true,\"authMethod\":\"api_key\"}").estado, "clave de API")
es("Pro", FuenteClaude.interpretarSesion("aviso\n{\"loggedIn\": true,\"authMethod\":\"claude.ai\",\"subscriptionType\":\"pro\"}").plan, "plan")
es(.error, FuenteClaude.interpretarSesion("").estado, "sin respuesta")

// Hora real del dato guardado por Claude Code
let hace40 = ahora.addingTimeInterval(-2400)
es(hace40, FuenteClaude.horaDeCache("{\"a\":1,\"cachedUsageUtilization\":{\"fetchedAtMs\":\(Int(hace40.timeIntervalSince1970 * 1000)),\"utilization\":{}}}", ahora), "hora de cache")
es(nil, FuenteClaude.horaDeCache("{}", ahora), "sin cache"); es(nil, FuenteClaude.horaDeCache("{\"cachedUsageUtilization\":{\"fetchedAtMs\":99999999999999}}", ahora), "hora futura")

// Codex
l = FuenteCodex.interpretar(Json.leer("{\"id\":2,\"result\":{\"account\":{\"type\":\"chatgpt\",\"planType\":\"plus\"}}}"),
    Json.leer("{\"id\":3,\"result\":{\"rateLimits\":{\"primary\":{\"usedPercent\":12,\"windowDurationMins\":300,\"resetsAt\":1797980000},\"secondary\":{\"usedPercent\":70,\"windowDurationMins\":10080,\"resetsAt\":1798400000},\"planType\":\"plus\"}}}"))
es(.ok, l.estado, "codex ok"); es("Plus", l.plan, "codex plan"); es("Sesión de 5 horas", l.medidores[0].nombre, "codex 5 h"); es("Semana", l.medidores[1].nombre, "codex semana")
es(.sinConectar, FuenteCodex.interpretar(Json.leer("{\"id\":2,\"result\":{\"account\":null,\"requiresOpenaiAuth\":true}}"), Json.leer("{\"id\":3,\"error\":{\"code\":-32600}}")).estado, "codex sin sesión")
l = FuenteCodex.interpretar(Json.leer("{\"id\":2,\"result\":{\"account\":{\"type\":\"chatgpt\"}}}"), Json.leer("{\"id\":3,\"error\":{\"code\":1}}"))
es(.noDisponible, l.estado, "codex falla el dato"); es(0, l.medidores.count, "codex no inventa")

// Redondeo, combinación, vejez, renovación
es(1, Medidas.entero(0.2), "0,2 no es 0"); es(99, Medidas.entero(99.7), "99,7 no es 100"); es(100, Medidas.entero(100), "100"); es(0, Medidas.entero(0), "0")
let bueno = Lectura(.ok, medidores: [Medidor(usado: 40, reinicio: ahora.addingTimeInterval(600))], tomadoEn: ahora.addingTimeInterval(-1800))
l = Lectura.combinar(bueno, Lectura(.sinInternet))
es(true, l.hayDatos, "sin internet conserva el dato"); es(bueno.tomadoEn, l.tomadoEn, "con su hora original"); es(.sinInternet, l.estado, "y dice por qué")
es(false, Lectura.combinar(bueno, Lectura(.vencido)).hayDatos, "sesión vencida borra el dato")
es(true, bueno.viejo(ahora, 5), "30 min es viejo"); es(false, bueno.viejo(ahora.addingTimeInterval(-1200), 5), "10 min no")
es(true, bueno.medidores[0].renovado(ahora.addingTimeInterval(660)), "renovado"); es(false, bueno.medidores[0].renovado(ahora), "todavía no")
es("2 h 24 min", Fechas.falta(144 * 60), "falta"); es("3 días 8 h", Fechas.falta(80 * 3600), "falta días"); es("1 día", Fechas.falta(86400), "un día")
let mza = TimeZone(identifier: "America/Argentina/Mendoza")!
es("hoy 20:23", Fechas.cuando(fecha("2026-12-22T23:23:00Z"), ahora, mza), "hoy"); es("mañana 05:00", Fechas.cuando(fecha("2026-12-23T07:59:59Z"), ahora, mza), "mañana, redondeado")
es("sáb 26 a las 01:59", Fechas.cuando(fecha("2026-12-26T04:59:00Z"), ahora, mza), "otro día")
let ida = Lectura.deJson(Json.leer(Json.escribir(bueno.aJson()))); es(bueno.tomadoEn, ida.tomadoEn, "guardar y leer"); es(40, ida.medidores.first?.usado, "guardar y leer %")

// Inglés: mismos datos, otros textos
var hs = Lectura.deJson(Json.leer(Json.escribir(FuenteClaude.interpretar(linea("{\"limits\":[{\"kind\":\"session\",\"percent\":37},{\"kind\":\"weekly_all\",\"percent\":61},{\"kind\":\"weekly_scoped\",\"percent\":5,\"scope\":{\"model\":{\"display_name\":\"Fable\"}}}]}"), ahora).0.aJson())))
func nombres() -> String { hs.medidores.map(\.nombre).joined(separator: "/") + "/" + (hs.medidores.dropFirst().first?.corto ?? "") }
es("Sesión de 5 horas/Semana/Semana, Fable/Sem", nombres(), "nombres guardados, en español"); es("queda 63 %", Mensajes.porcentaje(63, libre: true), "porcentaje")
Idioma.ingles = true; Fechas.doceHoras = { true }
es("5-hour session/Week/Week, Fable/Wk", nombres(), "los mismos, en inglés"); es("63% left", Mensajes.porcentaje(63, libre: true), "percent")
es("today at 8:23 PM", Fechas.cuando(fecha("2026-12-22T23:23:00Z"), ahora, mza), "today"); es("tomorrow at 5:00 AM", Fechas.cuando(fecha("2026-12-23T07:59:59Z"), ahora, mza), "tomorrow")
es("yesterday at 12:05 AM", Fechas.cuando(fecha("2026-12-21T03:05:00Z"), ahora, mza), "yesterday"); es("Sat 26 at 1:59 AM", Fechas.cuando(fecha("2026-12-26T04:59:00Z"), ahora, mza), "weekday")
Fechas.doceHoras = { false }; es("today at 20:23", Fechas.cuando(fecha("2026-12-22T23:23:00Z"), ahora, mza), "24 horas si la Mac lo usa")
es("3 days 8 h", Fechas.falta(80 * 3600), "days"); es("1 day", Fechas.falta(86400), "day")
for e in [Estado.cargando, .ok, .noInstalado, .sinConectar, .vencido, .sinInternet, .noDisponible, .sinSuscripcion, .error] { for c in [true, false] {
    let t = { [Mensajes.titulo(e, claude: c), Mensajes.detalle(e, claude: c), Mensajes.boton(e) ?? ""] }
    Idioma.ingles = true; let i = t(); Idioma.ingles = false; let k = t()
    for n in 0..<3 { es(k[n].isEmpty, i[n].isEmpty || i[n] == k[n], "texto en los dos idiomas: \(e) \(n)") }
} }

// Procesos: salida grande sin trabarse, corte por tiempo y programa que no existe
let env = ProcessInfo.processInfo.environment
es(300000, Procesos.correr("/bin/sh", ["-c", "head -c 300000 /dev/zero | tr '\\0' a"], carpeta: "/tmp", entorno: env, segundos: 20).texto.count, "salida grande")
let t0 = Date(); let corte = Procesos.correr("/bin/sh", ["-c", "sleep 30 & sleep 30"], carpeta: "/tmp", entorno: env, segundos: 1)
es(-1, corte.codigo, "corta lo que tarda"); es(true, Date().timeIntervalSince(t0) < 9, "y no se queda esperando a los hijos")
es(-1, Procesos.correr("/no/existe", [], carpeta: nil, entorno: env, segundos: 1).codigo, "programa que no existe")
es(nil, Procesos.entorno(para: "/x/claude", [:])["ANTHROPIC_API_KEY"], "sin clave de API"); es(true, Procesos.entorno(para: "/x/claude")["PATH"]!.hasPrefix("/x:"), "su carpeta en el PATH")

print("\(bien) bien, \(mal) mal")
exit(mal == 0 ? 0 : 1)
