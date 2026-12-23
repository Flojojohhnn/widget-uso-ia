import Foundation

/// Los mismos textos que la versión de Windows, en los dos idiomas.
public enum Mensajes {
    public static func titulo(_ e: Estado, claude: Bool) -> String {
        let prog = claude ? "Claude Code" : "Codex", quien = claude ? "Claude" : "OpenAI"
        switch e {
        case .cargando: return T("Checking usage…", "Consultando el uso…")
        case .noInstalado: return T(prog + " isn't installed", "Falta instalar " + prog)
        case .sinConectar: return T("Not connected", "Sin conectar")
        case .vencido: return T("Your session expired", "Se venció la sesión")
        case .sinInternet: return T("No internet", "Sin internet")
        case .noDisponible: return T(quien + " didn't send the data", quien + " no pasó el dato")
        case .sinSuscripcion: return T("Not using your subscription", "No está usando tu suscripción")
        case .error: return T("Couldn't read usage", "No pude leer el uso")
        case .ok: return ""
        }
    }

    public static func detalle(_ e: Estado, claude: Bool) -> String {
        let prog = claude ? "Claude Code" : "Codex"
        switch e {
        case .noInstalado: return T("The widget gets its data from \(prog), the official app.", "El widget le pide el dato a \(prog), el programa oficial.")
        case .sinConectar: return T("Sign in with your account once and you're set.", "Entrá con tu cuenta una vez y listo.")
        case .vencido: return T("Sign in again to see your usage.", "Volvé a entrar con tu cuenta para ver el uso.")
        case .sinInternet: return T("I'll try again once you're back online.", "Vuelvo a probar solo cuando haya conexión.")
        case .noDisponible: return T("I'll try again in a few minutes.", "Vuelvo a probar solo en unos minutos.")
        case .sinSuscripcion: return T(prog + " is using an API key. Sign in again with your account.", prog + " entró con una clave de API. Volvé a entrar con tu cuenta.")
        case .error: return T(prog + " gave an unexpected answer. I'll try again.", prog + " no contestó como esperaba. Vuelvo a probar solo.")
        case .ok, .cargando: return ""
        }
    }

    public static func boton(_ e: Estado) -> String? {
        switch e {
        case .noInstalado: return T("Install", "Instalar")
        case .sinConectar: return T("Connect", "Conectar")
        case .vencido, .sinSuscripcion: return T("Sign in again", "Entrar de nuevo")
        default: return nil
        }
    }

    public static func renovacion(_ m: Medidor, _ ahora: Date) -> String {
        guard let r = m.reinicio else { return m.usado <= 0 ? T("Not used yet", "Sin uso todavía") : T("No reset time", "Sin hora de renovación") }
        if m.renovado(ahora) { return T("Already reset, waiting for new data", "Ya se renovó, esperando el dato nuevo") }
        return T("Resets ", "Se renueva ") + Fechas.cuando(r, ahora) + T(", in ", ", en ") + Fechas.falta(r.timeIntervalSince(ahora))
    }

    public static func pie(_ l: Lectura, _ ahora: Date, _ intervaloMin: Int) -> String {
        guard l.hayDatos, let t = l.tomadoEn else { return "" }
        let h = Fechas.cuando(t.addingTimeInterval(-30), ahora, sinHoy: true)
        if l.estado == .ok && !l.viejo(ahora, intervaloMin) { return T("Updated ", "Actualizado ") + h }
        if l.estado == .ok || l.estado == .cargando { return T("Old data, from ", "Dato viejo, de ") + h }
        let sinDato = l.estado == .noDisponible || l.estado == .error
        return (sinDato ? T("No new data", "Sin dato nuevo") : titulo(l.estado, claude: true)) + T(". Last: ", ". Último: ") + h
    }

    /// "63% left", "queda 63 %".
    public static func porcentaje(_ v: Int, libre: Bool) -> String { T("\(v)% " + resto(libre), resto(libre) + " \(v) %") }
    public static func resto(_ libre: Bool) -> String { libre ? T("left", "queda") : T("used", "usado") }
}
