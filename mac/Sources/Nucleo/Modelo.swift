import Foundation

public enum Estado: String {
    case cargando = "Cargando", ok = "Ok"
    /// No está el programa oficial (Claude Code / Codex).
    case noInstalado = "NoInstalado", sinConectar = "SinConectar"
    /// Había una sesión y el proveedor la dio por terminada.
    case vencido = "Vencido", sinInternet = "SinInternet"
    /// Hay sesión e internet, pero el proveedor no devolvió el dato.
    case noDisponible = "NoDisponible"
    /// La sesión usa una clave de API: no hay límites de suscripción para mostrar.
    case sinSuscripcion = "SinSuscripcion", error = "Error"
}

/// Nombre en inglés, en español, y los dos cortos.
public typealias Nombres = (en: String, es: String, cortoEn: String, cortoEs: String)

/// Una barra: porcentaje usado de una ventana de tiempo y cuándo se renueva.
public struct Medidor: Equatable {
    public var id: String
    /// El nombre va en los dos idiomas: así un dato guardado se lee bien aunque después se cambie.
    public var nombreEn: String, nombreEs: String, cortoEn: String, cortoEs: String
    public var nombre: String { T(nombreEn, nombreEs) }
    public var corto: String { T(cortoEn, cortoEs) }
    /// 0 a 100, tal como lo informa el proveedor.
    public var usado: Double
    public var reinicio: Date?

    public init(id: String = "", _ n: Nombres = ("", "", "", ""), usado: Double, reinicio: Date? = nil) {
        self.id = id; (nombreEn, nombreEs, cortoEn, cortoEs) = n; self.usado = usado; self.reinicio = reinicio
    }

    public var libre: Double { 100 - usado }
    /// La ventana ya se renovó después de tomar el dato: el porcentaje guardado no vale más.
    public func renovado(_ ahora: Date) -> Bool { reinicio.map { $0 <= ahora } ?? false }
}

public struct Lectura {
    public var estado: Estado
    public var medidores: [Medidor]
    /// Cuándo se tomaron los porcentajes (no cuándo falló el último intento).
    public var tomadoEn: Date?
    public var plan: String?

    public init(_ estado: Estado = .cargando, medidores: [Medidor] = [], tomadoEn: Date? = nil, plan: String? = nil) {
        self.estado = estado; self.medidores = medidores; self.tomadoEn = tomadoEn; self.plan = plan
    }

    public var hayDatos: Bool { !medidores.isEmpty && tomadoEn != nil }

    /// Combina el intento nuevo con el último dato bueno. Si el fallo es pasajero se conserva el dato
    /// anterior con su hora real; si la cuenta ya no está conectada, se descarta.
    public static func combinar(_ anterior: Lectura, _ nueva: Lectura) -> Lectura {
        if nueva.estado == .ok || !anterior.hayDatos { return nueva }
        guard [.sinInternet, .noDisponible, .error, .cargando].contains(nueva.estado) else { return nueva }
        return Lectura(nueva.estado, medidores: anterior.medidores, tomadoEn: anterior.tomadoEn, plan: nueva.plan ?? anterior.plan)
    }

    /// El dato tiene más de lo razonable para el intervalo de actualización elegido.
    public func viejo(_ ahora: Date, _ intervaloMin: Int) -> Bool {
        guard let t = tomadoEn else { return false }
        return ahora.timeIntervalSince(t) / 60 > max(20, Double(intervaloMin) * 2.5)
    }

    public func aJson() -> [String: Any] {
        ["plan": plan as Any? ?? NSNull(), "tomado": tomadoEn.map(Fechas.aIso) as Any? ?? NSNull(),
         "medidores": medidores.map { m -> [String: Any] in
            ["id": m.id, "nombre": m.nombreEs, "corto": m.cortoEs, "nombreEn": m.nombreEn, "cortoEn": m.cortoEn, "usado": m.usado, "reinicio": m.reinicio.map(Fechas.aIso) as Any? ?? NSNull()]
         }]
    }

    public static func deJson(_ o: Any?) -> Lectura {
        var l = Lectura(.cargando, tomadoEn: Fechas.iso(Json.texto(o, "tomado")), plan: Json.texto(o, "plan"))
        for x in Json.lista(Json.en(o, "medidores")) {
            guard let u = Json.numero(x, "usado") else { continue }
            let n = Json.texto(x, "nombre") ?? "", c = Json.texto(x, "corto") ?? ""
            l.medidores.append(Medidor(id: Json.texto(x, "id") ?? "", (Json.texto(x, "nombreEn") ?? n, n, Json.texto(x, "cortoEn") ?? c, c),
                                       usado: Medidas.limitar(u), reinicio: Fechas.iso(Json.texto(x, "reinicio"))))
        }
        return l
    }
}

public enum Medidas {
    public static func limitar(_ p: Double) -> Double { p.isNaN ? 0 : min(100, max(0, p)) }

    /// Redondeo que nunca muestra 100 % ni 0 % si no es exactamente así.
    public static func entero(_ p: Double) -> Int {
        if p > 0 && p < 1 { return 1 }
        if p > 99 && p < 100 { return 99 }
        return Int(p.rounded(.toNearestOrAwayFromZero))
    }

    /// Lo que queda y lo usado siempre suman 100.
    public static func mostrar(_ m: Medidor, libre: Bool) -> Int {
        let u = entero(m.usado)
        return libre ? 100 - u : u
    }
}

public enum Fechas {
    /// Fecha ISO 8601; los decimales de segundo no hacen falta y se descartan.
    public static func iso(_ s: String?) -> Date? {
        guard let s = s, !s.isEmpty else { return nil }
        var t = s.replacingOccurrences(of: "\\.\\d+", with: "", options: .regularExpression)
        if t.range(of: "(Z|[+-]\\d{2}:?\\d{2})$", options: .regularExpression) == nil { t += "Z" }
        return ISO8601DateFormatter().date(from: t)
    }

    public static func aIso(_ d: Date) -> String { ISO8601DateFormatter().string(from: d) }

    /// En inglés, AM/PM o 24 horas según cómo esté configurada la Mac. En español, siempre 24.
    public static var doceHoras: () -> Bool = { DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .autoupdatingCurrent)?.contains("a") ?? false }

    /// "hoy 20:23", "mañana 04:59", "sáb 26 a las 04:59" en la hora de la compu.
    public static func cuando(_ d: Date, _ ahora: Date, _ zona: TimeZone = .current, sinHoy: Bool = false) -> String {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = zona
        // Se redondea al minuto: 04:59:59 se lee como 05:00.
        let l = d.addingTimeInterval(30)
        let c = cal.dateComponents([.day, .hour, .minute, .weekday], from: l)
        let h = c.hour!, hora = Idioma.ingles && doceHoras()
            ? "\(h % 12 == 0 ? 12 : h % 12):" + String(format: "%02d", c.minute!) + (h < 12 ? " AM" : " PM")
            : String(format: "%02d:%02d", h, c.minute!)
        switch cal.dateComponents([.day], from: cal.startOfDay(for: ahora), to: cal.startOfDay(for: l)).day! {
        case 0: return sinHoy ? hora : T("today at ", "hoy ") + hora
        case 1: return T("tomorrow at ", "mañana ") + hora
        case -1: return T("yesterday at ", "ayer ") + hora
        default: return T("Sun Mon Tue Wed Thu Fri Sat", "dom lun mar mié jue vie sáb").components(separatedBy: " ")[c.weekday! - 1] + " \(c.day!)" + T(" at ", " a las ") + hora
        }
    }

    public static func falta(_ segundos: TimeInterval) -> String {
        if segundos <= 0 { return T("a moment", "un momento") }
        var min = Int((segundos / 60).rounded(.up))
        if min < 60 { return "\(min) min" }
        var h = min / 60; min %= 60
        if h < 24 { return min == 0 ? "\(h) h" : "\(h) h \(min) min" }
        let d = h / 24; h %= 24
        let sd = d == 1 ? T("1 day", "1 día") : "\(d)" + T(" days", " días")
        return h == 0 ? sd : sd + " \(h) h"
    }
}

/// Acceso cómodo a lo que devuelve JSONSerialization, sin confundir números con verdadero o falso.
public enum Json {
    public static func leer(_ s: String) -> Any? {
        try? JSONSerialization.jsonObject(with: Data(s.utf8), options: [.fragmentsAllowed])
    }
    public static func escribir(_ o: Any) -> String {
        guard let d = try? JSONSerialization.data(withJSONObject: o, options: [.sortedKeys, .fragmentsAllowed]) else { return "null" }
        return String(decoding: d, as: UTF8.self)
    }
    public static func en(_ o: Any?, _ claves: String...) -> Any? { seguir(o, claves) }
    static func seguir(_ o: Any?, _ claves: [String]) -> Any? {
        var x = o
        for k in claves { x = (x as? [String: Any])?[k] }
        return x is NSNull ? nil : x
    }
    public static func texto(_ o: Any?, _ claves: String...) -> String? { seguir(o, claves) as? String }
    public static func lista(_ o: Any?) -> [Any] { o as? [Any] ?? [] }
    static func esLogico(_ n: NSNumber) -> Bool { String(cString: n.objCType) == "c" }
    public static func numero(_ o: Any?, _ claves: String...) -> Double? {
        guard let n = seguir(o, claves) as? NSNumber, !esLogico(n) else { return nil }
        return n.doubleValue
    }
    public static func logico(_ o: Any?, _ claves: String...) -> Bool? {
        guard let n = seguir(o, claves) as? NSNumber, esLogico(n) else { return nil }
        return n.boolValue
    }
}

/// Expresión regular: devuelve los grupos de cada coincidencia (nil si el grupo no participó).
func buscar(_ patron: String, _ s: String, _ op: NSRegularExpression.Options = []) -> [[String?]] {
    guard let r = try? NSRegularExpression(pattern: patron, options: op) else { return [] }
    let n = s as NSString
    return r.matches(in: s, range: NSRange(location: 0, length: n.length)).map { m in
        (0..<m.numberOfRanges).map { m.range(at: $0).location == NSNotFound ? nil : n.substring(with: m.range(at: $0)) }
    }
}
