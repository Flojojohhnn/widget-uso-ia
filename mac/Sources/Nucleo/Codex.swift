import Foundation

/// Lo que va contestando Codex (se usa siempre con la llave tomada).
private final class Respuestas: @unchecked Sendable { var cuenta: Any?, limites: Any? }

/// Límites de Codex incluidos en el plan de ChatGPT. Se los pide al Codex oficial por su interfaz
/// documentada (codex app-server, método account/rateLimits/read). No gasta tokens ni lee credenciales.
public final class FuenteCodex: @unchecked Sendable {
    public var rutaManual: String?, carpeta: String?
    public var tuvoSesion = false
    public var hayInternet: () -> Bool = { true }
    public var espera = 30.0

    public init() {}

    public func ubicar() -> String? { Procesos.buscarPrograma("codex", manual: rutaManual) }

    public func leer() -> Lectura {
        guard let exe = ubicar() else { return Lectura(.noInstalado) }
        guard let (cuenta, limites) = preguntar(exe) else { return Lectura(hayInternet() ? .error : .sinInternet) }
        var l = FuenteCodex.interpretar(cuenta, limites)
        if l.estado == .ok || l.estado == .noDisponible { tuvoSesion = true }
        if l.estado == .sinConectar && tuvoSesion { l.estado = .vencido }
        if l.estado == .noDisponible && !hayInternet() { l.estado = .sinInternet }
        return l
    }

    private func preguntar(_ exe: String) -> (Any?, Any?)? {
        let p = Procesos.armar(exe, ["app-server"], carpeta, Procesos.entorno(para: exe))
        let entrada = Pipe(), salida = Pipe()
        p.standardInput = entrada; p.standardOutput = salida; p.standardError = FileHandle.nullDevice
        let inicio = DispatchSemaphore(value: 0), fin = DispatchSemaphore(value: 0), llave = NSLock()
        let r = Respuestas()
        guard (try? p.run()) != nil else { return nil }
        let h = salida.fileHandleForReading
        Thread.detachNewThread {
            var resto = Data()
            while true {
                let d = h.availableData
                if d.isEmpty { break }
                resto.append(d)
                while let i = resto.firstIndex(of: 10) {
                    let o = Json.leer(String(decoding: resto[resto.startIndex..<i], as: UTF8.self))
                    resto = Data(resto[resto.index(after: i)...])
                    llave.lock()
                    switch Json.numero(o, "id") {
                    case 1: inicio.signal()
                    case 2: r.cuenta = o
                    case 3: r.limites = o
                    default: break
                    }
                    let listo = r.cuenta != nil && r.limites != nil
                    llave.unlock()
                    if listo { fin.signal() }
                }
            }
            inicio.signal(); fin.signal()
        }
        func enviar(_ s: String) { try? entrada.fileHandleForWriting.write(contentsOf: Data((s + "\n").utf8)) }
        enviar("{\"id\":1,\"method\":\"initialize\",\"params\":{\"clientInfo\":{\"name\":\"uso_ia\",\"title\":\"Uso IA\",\"version\":\"1.0\"}}}")
        if inicio.wait(timeout: .now() + espera) == .success {
            enviar("{\"method\":\"initialized\"}")
            enviar("{\"id\":2,\"method\":\"account/read\",\"params\":{}}")
            enviar("{\"id\":3,\"method\":\"account/rateLimits/read\"}")
            _ = fin.wait(timeout: .now() + espera)
        }
        try? entrada.fileHandleForWriting.close()
        for _ in 0..<30 where p.isRunning { usleep(50_000) }
        Procesos.matar(p)
        llave.lock(); defer { llave.unlock() }
        return r.cuenta == nil && r.limites == nil ? nil : (r.cuenta, r.limites)
    }

    public static func interpretar(_ cuenta: Any?, _ limites: Any?) -> Lectura {
        if Json.en(cuenta, "result") != nil && Json.en(cuenta, "result", "account") == nil { return Lectura(.sinConectar) }
        if Json.texto(cuenta, "result", "account", "type") == "apiKey" { return Lectura(.sinSuscripcion) }
        let r = Json.en(limites, "result", "rateLimits")
        let plan = Json.texto(r, "planType") ?? Json.texto(cuenta, "result", "account", "planType")
        var l = Lectura(.noDisponible, plan: plan == "unknown" ? nil : FuenteClaude.mayuscula(plan))
        for k in ["primary", "secondary"] {
            guard let u = Json.numero(r, k, "usedPercent") else { continue }
            l.medidores.append(Medidor(id: k, nombres(Json.numero(r, k, "windowDurationMins")), usado: Medidas.limitar(u), reinicio: Json.numero(r, k, "resetsAt").map { Date(timeIntervalSince1970: $0) }))
        }
        if !l.medidores.isEmpty { l.estado = .ok; l.tomadoEn = Date() }
        return l
    }

    static func nombres(_ min: Double?) -> Nombres {
        guard let m = min.map({ Int($0) }) else { return ("Limit", "Límite", "Lim", "Lím") }
        let d = Int((Double(m) / 1440).rounded()), h = Int((Double(m) / 60).rounded())
        if (10000...10160).contains(m) { return ("Week", "Semana", "Wk", "Sem") }
        if (40000...45000).contains(m) { return ("Month", "Mes", "Mo", "Mes") }
        if m >= 1440 { return ("\(d)-day window", "Ventana de \(d) días", "\(d) d", "\(d) d") }
        if m >= 60 { return ("\(h)-hour session", "Sesión de \(h) horas", "\(h) h", "\(h) h") }
        return ("\(m)-min window", "Ventana de \(m) min", "\(m) min", "\(m) min")
    }
}
