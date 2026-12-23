import Foundation

/// Lee el uso de la suscripción pidiéndoselo al Claude Code oficial, sin modificarlo:
///   claude -p "/usage" --output-format stream-json
/// Es un comando local: no manda ningún mensaje al modelo ni gasta tokens.
/// El widget no lee, no guarda y no transmite credenciales; la sesión (en Mac, en el Llavero) la maneja Claude Code.
public final class FuenteClaude: @unchecked Sendable {
    public var rutaManual: String?, carpeta: String?
    public var tuvoSesion = false
    public var hayInternet: () -> Bool = { true }
    public var espera = 60.0
    private var planVisto: String?

    public init() {}

    public func ubicar() -> String? { Procesos.buscarPrograma("claude", manual: rutaManual) }

    private func correr(_ exe: String, _ segundos: Double, _ args: [String]) -> Salida {
        Procesos.correr(exe, args, carpeta: carpeta, entorno: Procesos.entorno(para: exe, ["DISABLE_TELEMETRY": "1", "DISABLE_ERROR_REPORTING": "1"]), segundos: segundos)
    }

    public func leer() -> Lectura {
        guard let exe = ubicar() else { return Lectura(.noInstalado) }
        let basicos = ["-p", "/usage", "--output-format", "stream-json", "--verbose", "--no-session-persistence"]
        var s = correr(exe, espera, basicos + ["--safe-mode"])
        if s.codigo != 0 && s.errores.range(of: "unknown option", options: .caseInsensitive) != nil { s = correr(exe, espera, basicos) }

        var (l, conSesion) = FuenteClaude.interpretar(s.texto, Date())
        if l.estado == .ok {
            tuvoSesion = true
            l.tomadoEn = horaReal() ?? Date()
            if planVisto == nil { _ = sesion(exe) }
            l.plan = planVisto
            return l
        }
        // Sin porcentajes: se pregunta por la sesión para poder explicar por qué.
        let ses = sesion(exe)
        if ses.estado == .sinConectar { return Lectura(tuvoSesion ? .vencido : .sinConectar) }
        if ses.estado == .sinSuscripcion { return ses }
        if ses.estado == .ok || conSesion {
            tuvoSesion = true
            return Lectura(hayInternet() ? .noDisponible : .sinInternet, plan: ses.plan)
        }
        return Lectura(hayInternet() ? .error : .sinInternet)
    }

    /// claude auth status: consulta local, sin red.
    private func sesion(_ exe: String) -> Lectura {
        let l = FuenteClaude.interpretarSesion(correr(exe, 30, ["auth", "status"]).texto)
        if let p = l.plan { planVisto = p }
        return l
    }

    public static func interpretarSesion(_ t: String) -> Lectura {
        guard let a = t.firstIndex(of: "{"), let b = t.lastIndex(of: "}"), a < b, let o = Json.leer(String(t[a...b])),
              let dentro = Json.logico(o, "loggedIn") else { return Lectura(.error) }
        if !dentro { return Lectura(.sinConectar) }
        let metodo = Json.texto(o, "authMethod") ?? ""
        if metodo.hasPrefix("api_key") || metodo == "third_party" { return Lectura(.sinSuscripcion) }
        return Lectura(.ok, plan: mayuscula(Json.texto(o, "subscriptionType")))
    }

    static func mayuscula(_ p: String?) -> String? {
        guard let p = p, !p.isEmpty else { return nil }
        return p.prefix(1).uppercased() + p.dropFirst()
    }

    /// Claude Code puede contestar con el último dato que guardó (hasta una hora). Para no mostrarlo como
    /// nuevo, se busca la hora de esa consulta en su archivo de estado. Es lo único que se lee de ahí:
    /// ese archivo no es el de credenciales.
    private func horaReal() -> Date? {
        let dir = ProcessInfo.processInfo.environment["CLAUDE_CONFIG_DIR"].flatMap { $0.isEmpty ? nil : $0 } ?? NSHomeDirectory()
        guard let t = try? String(contentsOfFile: dir + "/.claude.json", encoding: .utf8) else { return nil }
        return FuenteClaude.horaDeCache(t, Date())
    }

    public static func horaDeCache(_ t: String, _ ahora: Date) -> Date? {
        guard let g = buscar("\"cachedUsageUtilization\"\\s*:\\s*\\{\\s*\"fetchedAtMs\"\\s*:\\s*(\\d{10,16})", t).first?[1], let ms = Double(g) else { return nil }
        let h = Date(timeIntervalSince1970: ms / 1000)
        return h > ahora.addingTimeInterval(60) || h < ahora.addingTimeInterval(-86400) ? nil : h
    }

    /// Interpreta la salida de /usage. Si no hay porcentajes, el estado queda en noDisponible.
    public static func interpretar(_ salida: String, _ ahora: Date) -> (Lectura, conSesion: Bool) {
        var texto: String?, informe: Any?
        for linea in salida.split(whereSeparator: { $0.isNewline }) {
            let t = linea.trimmingCharacters(in: .whitespaces)
            guard t.hasPrefix("{"), let o = Json.leer(t) else { continue }
            switch Json.texto(o, "type") {
            case "assistant":
                informe = Json.en(o, "usage_report") ?? informe
                for c in Json.lista(Json.en(o, "message", "content")) { texto = Json.texto(c, "text") ?? texto }
            case "result": texto = Json.texto(o, "result") ?? texto
            default: break
            }
        }
        var l = Lectura(.noDisponible)
        var conSesion = informe != nil || texto?.range(of: "using your subscription", options: .caseInsensitive) != nil
        for x in Json.lista(Json.en(informe, "rate_limits", "limits")) {
            guard let p = Json.numero(x, "percent") else { continue }
            let alcance = Json.texto(x, "scope", "model", "display_name") ?? Json.texto(x, "scope", "surface", "display_name")
            l.medidores.append(crear(Json.texto(x, "kind") ?? "", Json.texto(x, "group"), alcance, p, Fechas.iso(Json.texto(x, "resets_at"))))
        }
        // Versiones anteriores de Claude Code solo devuelven el texto.
        if l.medidores.isEmpty, let t = texto { l.medidores = desdeTexto(t, ahora) }
        if !l.medidores.isEmpty { l.estado = .ok; conSesion = true }
        return (l, conSesion)
    }

    static func crear(_ tipo: String, _ grupo: String?, _ alcance: String?, _ usado: Double, _ reinicio: Date?) -> Medidor {
        let n: Nombres
        if tipo == "session" || (grupo == "session" && alcance == nil) { n = ("5-hour session", "Sesión de 5 horas", "5 h", "5 h") }
        else if let a = alcance { n = grupo == "session" ? ("Session, " + a, "Sesión, " + a, a, a) : ("Week, " + a, "Semana, " + a, a, a) }
        else if tipo == "weekly_all" || grupo == "weekly" { n = ("Week", "Semana", "Wk", "Sem") }
        else if tipo.isEmpty { n = ("Limit", "Límite", "Limit", "Límite") }
        else { let t = tipo.replacingOccurrences(of: "_", with: " "); n = (t, t, t, t) }
        return Medidor(id: tipo + (alcance.map { ":" + $0 } ?? ""), n, usado: Medidas.limitar(usado), reinicio: reinicio)
    }

    static func desdeTexto(_ t: String, _ ahora: Date) -> [Medidor] {
        let patron = "^\\s*Current (session|week)(?: \\(([^)]*)\\))?:\\s*(\\d+(?:\\.\\d+)?)% used(?:.*?resets\\s+(.+?))?\\s*$"
        return buscar(patron, t.replacingOccurrences(of: "\r", with: ""), [.caseInsensitive, .anchorsMatchLines]).map { g in
            let ses = g[1]!.lowercased() == "session"
            var a = g[2]?.trimmingCharacters(in: .whitespaces)
            if a?.lowercased().hasPrefix("all") == true { a = nil }
            a = a?.replacingOccurrences(of: "\\s+only$", with: "", options: [.regularExpression, .caseInsensitive])
            return crear(ses ? "session" : a == nil ? "weekly_all" : "weekly_scoped", ses ? "session" : "weekly", a, Double(g[3]!)!, g[4].flatMap { fechaTexto($0, ahora) })
        }
    }

    /// "Dec 22, 11:23pm (America/Argentina/Mendoza)", "11pm", "Dec 26, 5am (UTC)": hora local salvo UTC.
    public static func fechaTexto(_ s: String, _ ahora: Date) -> Date? {
        guard let g = buscar("^(?:([A-Za-z]{3})[a-z]* (\\d{1,2})(?:,| at)\\s*)?(\\d{1,2})(?::(\\d{2}))?\\s*(am|pm)(?:\\s*\\(([^)]+)\\))?$", s, .caseInsensitive).first else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = ["UTC", "Etc/UTC", "GMT"].contains(g[6] ?? "") ? TimeZone(secondsFromGMT: 0)! : .current
        let min = Int(g[4] ?? "0")!, h = Int(g[3]!)! % 12 + (g[5]!.lowercased() == "pm" ? 12 : 0)
        if min > 59 { return nil }
        var c = cal.dateComponents([.year, .month, .day], from: ahora); c.hour = h; c.minute = min
        if let m = g[1] {
            guard let i = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"].firstIndex(of: m.lowercased()) else { return nil }
            c.month = i + 1; c.day = Int(g[2]!)!
            guard c.isValidDate(in: cal), let d = cal.date(from: c) else { return nil }
            return d.timeIntervalSince(ahora) < -180 * 86400 ? cal.date(byAdding: .year, value: 1, to: d) : d
        }
        guard let d = cal.date(from: c) else { return nil }
        return d < ahora.addingTimeInterval(-60) ? cal.date(byAdding: .day, value: 1, to: d) : d
    }
}
