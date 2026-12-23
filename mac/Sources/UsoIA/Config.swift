import AppKit
import Nucleo
import ServiceManagement

/// Preferencias del widget. Acá no hay ni usuario, ni clave, ni token.
final class Config {
    static let carpeta = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("UsoIA")
    static let trabajo = carpeta.appendingPathComponent("trabajo")
    private static let archivo = carpeta.appendingPathComponent("config.json"), ultimo = carpeta.appendingPathComponent("ultimo-dato.json")

    var enBarra = false, rincon = "abajo-derecha", dx = 16.0, dy = 16.0, pantalla: String?
    var libre = true, escala = 1.0, fondo = 0.96, siempreArriba = true, intervalo = 5
    var ingles = true
    var gpt: Bool?, rutaClaude: String?, rutaCodex: String?, tuvoClaude = false, tuvoCodex = false

    static func cargar() -> Config {
        let c = Config()
        guard let t = try? String(contentsOf: archivo, encoding: .utf8), let o = Json.leer(t) else { return c }
        func entre(_ v: Double, _ a: Double, _ b: Double) -> Double { min(b, max(a, v)) }
        c.enBarra = Json.logico(o, "enBarra") ?? c.enBarra
        c.rincon = Json.texto(o, "rincon") ?? c.rincon
        c.dx = Json.numero(o, "dx") ?? c.dx; c.dy = Json.numero(o, "dy") ?? c.dy
        c.pantalla = Json.texto(o, "pantalla")
        c.libre = Json.logico(o, "libre") ?? c.libre
        c.escala = entre(Json.numero(o, "escala") ?? 1, 0.8, 1.6)
        c.fondo = entre(Json.numero(o, "fondo") ?? c.fondo, 0.75, 1)
        c.siempreArriba = Json.logico(o, "siempreArriba") ?? c.siempreArriba
        c.intervalo = Int(entre(Json.numero(o, "intervalo") ?? 5, 3, 60))
        c.gpt = Json.logico(o, "gpt"); c.ingles = Json.texto(o, "idioma") != "es"
        c.rutaClaude = Json.texto(o, "rutaClaude"); c.rutaCodex = Json.texto(o, "rutaCodex")
        c.tuvoClaude = Json.logico(o, "tuvoClaude") ?? false; c.tuvoCodex = Json.logico(o, "tuvoCodex") ?? false
        return c
    }

    func guardar() {
        var o: [String: Any] = ["enBarra": enBarra, "rincon": rincon, "dx": dx, "dy": dy, "libre": libre, "escala": escala, "fondo": fondo,
                                "siempreArriba": siempreArriba, "intervalo": intervalo, "tuvoClaude": tuvoClaude, "tuvoCodex": tuvoCodex,
                                "idioma": ingles ? "en" : "es"]
        o["pantalla"] = pantalla; o["gpt"] = gpt; o["rutaClaude"] = rutaClaude; o["rutaCodex"] = rutaCodex
        Config.escribir(Config.archivo, o)
    }

    private static func escribir(_ f: URL, _ o: Any) {
        do {
            try FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
            try Data(Json.escribir(o).utf8).write(to: f, options: .atomic)
        } catch { Registro.anotar("No pude guardar " + f.lastPathComponent) }
    }

    /// Guarda solo porcentajes y horas, para mostrarlos (con su hora real) apenas arranca.
    static func guardarUltimo(_ claude: Lectura, _ codex: Lectura) {
        escribir(ultimo, ["claude": claude.hayDatos ? claude.aJson() : NSNull(), "codex": codex.hayDatos ? codex.aJson() : NSNull()] as [String: Any])
    }

    static func cargarUltimo() -> (Lectura, Lectura) {
        let o = (try? String(contentsOf: ultimo, encoding: .utf8)).flatMap(Json.leer)
        return (Lectura.deJson(Json.en(o, "claude")), Lectura.deJson(Json.en(o, "codex")))
    }

    // MARK: abrir al iniciar sesión, por el mecanismo de macOS (Configuración del Sistema > General > Ítems de inicio)

    static var alIniciar: Bool { SMAppService.mainApp.status == .enabled }

    /// Devuelve el texto a mostrar si hace falta algo del usuario.
    static func ponerAlIniciar(_ si: Bool) -> String? {
        let ruta = Bundle.main.bundlePath
        if si && (ruta.hasPrefix("/Volumes/") || ruta.contains("/AppTranslocation/")) {
            return T("First move Uso IA to the Applications folder and open it from there.", "Primero pasá Uso IA a la carpeta Aplicaciones y abrila desde ahí.")
        }
        do {
            if si { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch { Registro.anotar("No pude cambiar el inicio de sesión: \((error as NSError).code)") }
        if si && SMAppService.mainApp.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
            return T("macOS needs you to allow it: turn on Uso IA in Login Items.", "macOS pide que lo permitas vos: activá Uso IA en Ítems de inicio.")
        }
        return si && !alIniciar ? T("macOS didn't allow it. You can add Uso IA by hand in System Settings, General, Login Items.", "macOS no lo permitió. Podés agregar Uso IA a mano en Configuración del Sistema, General, Ítems de inicio.") : nil
    }
}

/// Registro chico, solo con cambios de estado. Nunca guarda lo que contestan los programas.
enum Registro {
    private static let cola = DispatchQueue(label: "registro")
    static func anotar(_ s: String) {
        cola.async {
            let f = Config.carpeta.appendingPathComponent("registro.txt"), fm = FileManager.default
            try? fm.createDirectory(at: Config.carpeta, withIntermediateDirectories: true)
            if let n = (try? fm.attributesOfItem(atPath: f.path))?[.size] as? Int, n > 100_000 { try? fm.removeItem(at: f) }
            if !fm.fileExists(atPath: f.path) { fm.createFile(atPath: f.path, contents: nil) }
            guard let h = try? FileHandle(forWritingTo: f) else { return }
            let d = DateFormatter(); d.locale = Locale(identifier: "en_US_POSIX"); d.dateFormat = "yyyy-MM-dd HH:mm:ss"
            _ = try? h.seekToEnd(); try? h.write(contentsOf: Data((d.string(from: Date()) + "  " + s + "\n").utf8)); try? h.close()
        }
    }
}
