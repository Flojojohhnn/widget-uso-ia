import Foundation

/// Los mismos textos que la versión de Windows.
public enum Mensajes {
    static func programa(_ claude: Bool) -> String { claude ? "Claude Code" : "Codex" }

    public static func titulo(_ e: Estado, claude: Bool) -> String {
        switch e {
        case .cargando: return "Consultando el uso…"
        case .noInstalado: return "Falta instalar " + programa(claude)
        case .sinConectar: return "Sin conectar"
        case .vencido: return "Se venció la sesión"
        case .sinInternet: return "Sin internet"
        case .noDisponible: return claude ? "Claude no pasó el dato" : "OpenAI no pasó el dato"
        case .sinSuscripcion: return "No está usando tu suscripción"
        case .error: return "No pude leer el uso"
        case .ok: return ""
        }
    }

    public static func detalle(_ e: Estado, claude: Bool) -> String {
        let prog = programa(claude)
        switch e {
        case .noInstalado: return "El widget le pide el dato a \(prog), el programa oficial."
        case .sinConectar: return "Entrá con tu cuenta una vez y listo."
        case .vencido: return "Volvé a entrar con tu cuenta para ver el uso."
        case .sinInternet: return "Vuelvo a probar solo cuando haya conexión."
        case .noDisponible: return "Vuelvo a probar solo en unos minutos."
        case .sinSuscripcion: return prog + " entró con una clave de API. Volvé a entrar con tu cuenta."
        case .error: return prog + " no contestó como esperaba. Vuelvo a probar solo."
        case .ok, .cargando: return ""
        }
    }

    public static func boton(_ e: Estado) -> String? {
        switch e {
        case .noInstalado: return "Instalar"
        case .sinConectar: return "Conectar"
        case .vencido, .sinSuscripcion: return "Entrar de nuevo"
        default: return nil
        }
    }

    public static func renovacion(_ m: Medidor, _ ahora: Date) -> String {
        guard let r = m.reinicio else { return m.usado <= 0 ? "Sin uso todavía" : "Sin hora de renovación" }
        if m.renovado(ahora) { return "Ya se renovó, esperando el dato nuevo" }
        return "Se renueva " + Fechas.cuando(r, ahora) + ", en " + Fechas.falta(r.timeIntervalSince(ahora))
    }

    public static func pie(_ l: Lectura, _ ahora: Date, _ intervaloMin: Int) -> String {
        guard l.hayDatos, let t = l.tomadoEn else { return "" }
        var h = Fechas.cuando(t.addingTimeInterval(-30), ahora)
        if h.hasPrefix("hoy ") { h = String(h.dropFirst(4)) }
        if l.estado == .ok && !l.viejo(ahora, intervaloMin) { return "Actualizado " + h }
        if l.estado == .ok || l.estado == .cargando { return "Dato viejo, de " + h }
        let motivo = l.estado == .noDisponible || l.estado == .error ? "Sin dato nuevo" : titulo(l.estado, claude: true)
        return motivo + ". Último: " + h
    }
}
