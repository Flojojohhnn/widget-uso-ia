import AppKit
import Network
import Nucleo

/// Decide cuándo consultar y guarda el estado que muestran el widget, la barra de menú y los ajustes.
@MainActor
final class Motor: ObservableObject {
    let config: Config
    private(set) var claude: Lectura, codex: Lectura
    private(set) var leyendo = false
    /// Hay una ventana de instalación o de ingreso abierta en la Terminal.
    private(set) var esperando = false
    var alCambiar: [() -> Void] = []

    private let fClaude = FuenteClaude(), fCodex = FuenteCodex()
    private let cola = DispatchQueue(label: "consultas", qos: .utility)
    private let red = NWPathMonitor()
    private var reloj: Timer?, ultimoIntento = Date.distantPast, otraVez = false, yaProbeCodex = false

    init(_ c: Config) {
        config = c; Idioma.ingles = c.ingles
        (claude, codex) = Config.cargarUltimo()
        fClaude.tuvoSesion = c.tuvoClaude; fCodex.tuvoSesion = c.tuvoCodex
        // Carpeta propia: así Claude Code no mira ningún proyecto.
        if (try? FileManager.default.createDirectory(at: Config.trabajo, withIntermediateDirectories: true)) != nil {
            fClaude.carpeta = Config.trabajo.path; fCodex.carpeta = Config.trabajo.path
        }
        fClaude.hayInternet = { Motor.llega("api.anthropic.com") }
        fCodex.hayInternet = { Motor.llega("chatgpt.com") }
    }

    func arrancar() {
        let t = Timer(timeInterval: 15, repeats: true) { [weak self] _ in DispatchQueue.main.async { self?.tic() } }
        t.tolerance = 3; RunLoop.main.add(t, forMode: .common); reloj = t
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            // Se le da un momento a la red para volver.
            DispatchQueue.main.asyncAfter(deadline: .now() + 20) { self?.refrescar() }
        }
        red.pathUpdateHandler = { [weak self] p in
            guard p.status == .satisfied else { return }
            DispatchQueue.main.async { if let s = self, s.claude.estado == .sinInternet || s.codex.estado == .sinInternet { s.refrescar() } }
        }
        red.start(queue: DispatchQueue(label: "red"))
        refrescar()
    }

    nonisolated private static func llega(_ host: String) -> Bool {
        if let p = ProcessInfo.processInfo.environment["HTTPS_PROXY"], !p.isEmpty { return true }
        let c = NWConnection(host: NWEndpoint.Host(host), port: 443, using: .tcp), fin = DispatchSemaphore(value: 0)
        c.stateUpdateHandler = { e in
            switch e {
            case .ready, .failed: fin.signal()
            default: break
            }
        }
        c.start(queue: DispatchQueue(label: "llega"))
        _ = fin.wait(timeout: .now() + 5)
        defer { c.cancel() }
        return c.state == .ready
    }

    private func tic() {
        let ahora = Date(), pasaron = ahora.timeIntervalSince(ultimoIntento)
        let renovo = (claude.medidores + codex.medidores).contains { $0.renovado(ahora.addingTimeInterval(-20)) }
        if pasaron >= Double(config.intervalo * 60) || (claude.estado == .sinInternet && pasaron >= 60) || (renovo && pasaron >= 180) { refrescar() } else { avisar() }
    }

    func avisar() { objectWillChange.send(); alCambiar.forEach { $0() } }

    /// Todo lo que está a la vista se vuelve a escribir en el momento.
    func cambiarIdioma(ingles: Bool) {
        config.ingles = ingles; Idioma.ingles = ingles
        config.guardar(); avisar()
    }

    /// Actualización a mano: no más de una cada 15 segundos.
    func refrescarAMano() { if Date().timeIntervalSince(ultimoIntento) >= 15 { refrescar() } }

    func refrescar() {
        if leyendo { otraVez = true; return }
        leyendo = true; ultimoIntento = Date(); avisar()
        fClaude.rutaManual = config.rutaClaude; fCodex.rutaManual = config.rutaCodex
        let quiereGpt = config.gpt == true || (config.gpt == nil && !yaProbeCodex); yaProbeCodex = true
        let fa = fClaude, fb = fCodex
        cola.async { [weak self] in
            let a = fa.leer(), b = quiereGpt ? fb.leer() : Lectura(.cargando)
            DispatchQueue.main.async { self?.recibir(a, b, quiereGpt) }
        }
    }

    private func recibir(_ a: Lectura, _ b: Lectura, _ quiereGpt: Bool) {
        leyendo = false
        if a.estado != claude.estado { Registro.anotar("Claude: " + a.estado.rawValue) }
        if quiereGpt && b.estado != codex.estado { Registro.anotar("Codex: " + b.estado.rawValue) }
        claude = Lectura.combinar(claude, a)
        codex = quiereGpt ? Lectura.combinar(codex, b) : b
        // La primera vez, GPT aparece solo si Codex ya está instalado y con la sesión abierta.
        if config.gpt == nil && b.estado == .ok { config.gpt = true }
        config.tuvoClaude = fClaude.tuvoSesion; config.tuvoCodex = fCodex.tuvoSesion
        config.guardar(); Config.guardarUltimo(claude, codex)
        avisar()
        if otraVez { otraVez = false; refrescar() }
    }

    /// Instala o abre el ingreso oficial, según lo que falte. Todo pasa en la Terminal, con el programa del proveedor.
    func resolver(claude c: Bool) {
        // Fuera del manejo del clic, para que el botón no quede apretado mientras se pregunta.
        DispatchQueue.main.async { [weak self] in
            guard let s = self else { return }
            if (c ? s.claude : s.codex).estado == .noInstalado { s.instalar(claude: c) } else { s.entrar(claude: c) }
        }
    }

    func entrar(claude c: Bool) {
        guard let exe = c ? fClaude.ubicar() : fCodex.ubicar() else { instalar(claude: c); return }
        enTerminal(T("Sign in with your account", "Entrar con tu cuenta"), Motor.comillas(exe) + (c ? " auth login --claudeai" : " login"))
    }

    private func instalar(claude c: Bool) {
        let prog = c ? "Claude Code" : "Codex", sitio = c ? "claude.ai" : "chatgpt.com", quien = c ? "Anthropic" : "OpenAI"
        guard Pregunta.hacer(T("Install ", "Instalar ") + prog, T("\(prog) is \(quien)'s official app, and it gives the widget its data.\n\nTerminal will open to download and install it from \(sitio).",
            "\(prog) es el programa oficial de \(quien) que le da el dato al widget.\n\nSe va a abrir la Terminal, que lo descarga e instala desde \(sitio)."), si: T("Install", "Instalar"), no: T("Not now", "Ahora no")) else { return }
        enTerminal(T("Install ", "Instalar ") + prog, c ? "curl -fsSL https://claude.ai/install.sh | bash" : "curl -fsSL https://chatgpt.com/codex/install.sh | sh")
    }

    private static func comillas(_ s: String) -> String { "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'" }

    /// Abre la Terminal con un guion de texto fijo. El guion anota su número de proceso para saber cuándo terminó.
    private func enTerminal(_ titulo: String, _ orden: String) {
        if esperando { return }
        let guion = Config.trabajo.appendingPathComponent("abrir.command"), marca = Config.trabajo.appendingPathComponent("abrir.pid")
        var t = "#!/bin/bash\necho $$ > \(Motor.comillas(marca.path))\nunset \(Procesos.clavesDeApi.joined(separator: " "))\n"
        if let d = ProcessInfo.processInfo.environment["CLAUDE_CONFIG_DIR"], !d.isEmpty { t += "export CLAUDE_CONFIG_DIR=\(Motor.comillas(d))\n" }
        t += "cd \"$HOME\"; clear; echo \(Motor.comillas("Uso IA: " + titulo)); echo\n\(orden)\necho; echo \(Motor.comillas(T("You can close this window now and go back to the widget.", "Ya podés cerrar esta ventana para volver al widget.")))\n"
        try? FileManager.default.removeItem(at: marca)
        guard (try? Data(t.utf8).write(to: guion, options: .atomic)) != nil,
              (try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: guion.path)) != nil else { noAbrio(); return }
        esperando = true; avisar()
        DispatchQueue.global().async { [weak self] in
            let s = Procesos.correr("/usr/bin/open", ["-b", "com.apple.Terminal", guion.path], carpeta: nil, entorno: ProcessInfo.processInfo.environment, segundos: 60)
            DispatchQueue.main.async {
                if s.codigo != 0 { self?.esperando = false; self?.avisar(); self?.noAbrio() } else { self?.vigilar(marca, desde: Date()) }
            }
        }
    }

    private func vigilar(_ marca: URL, desde: Date) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            guard let self = self else { return }
            let pid = (try? String(contentsOf: marca, encoding: .utf8)).flatMap { Int32($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
            let sigue = pid.map { kill($0, 0) == 0 } ?? (Date().timeIntervalSince(desde) < 60)
            if sigue { self.vigilar(marca, desde: desde); return }
            self.esperando = false
            self.refrescar()
        }
    }

    private func noAbrio() {
        Registro.anotar("No pude abrir la Terminal")
        _ = Pregunta.hacer(T("I couldn't open Terminal", "No pude abrir la Terminal"), T("Please try again.", "Probá de nuevo."), si: T("OK", "Entendido"), no: nil)
    }
}

@MainActor
enum Pregunta {
    static func hacer(_ titulo: String, _ texto: String, si: String, no: String?) -> Bool {
        let a = NSAlert()
        a.messageText = titulo; a.informativeText = texto
        a.addButton(withTitle: si)
        if let n = no { a.addButton(withTitle: n) }
        a.window.level = .floating
        NSApp.activate(ignoringOtherApps: true)
        return a.runModal() == .alertFirstButtonReturn
    }
}
