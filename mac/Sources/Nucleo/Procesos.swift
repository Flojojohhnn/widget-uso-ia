import Foundation

public struct Salida {
    public var codigo: Int32 = -1
    public var texto = "", errores = ""
}

public enum Procesos {
    /// Claves que harían que los programas oficiales no usen la suscripción.
    public static let clavesDeApi = ["ANTHROPIC_API_KEY", "ANTHROPIC_AUTH_TOKEN", "OPENAI_API_KEY", "CLAUDECODE"]
    static var casa: String { NSHomeDirectory() }

    /// Una app de Mac no hereda el PATH de la Terminal: estas son las carpetas donde quedan estos programas.
    static func carpetas() -> [String] {
        var c = [".local/bin", ".claude/local", ".npm-global/bin", ".volta/bin", ".bun/bin"].map { casa + "/" + $0 }
        c.insert(contentsOf: ["/opt/homebrew/bin", "/usr/local/bin"], at: 1)
        for (base, resto) in [(casa + "/.nvm/versions/node", "/bin"), (casa + "/Library/Application Support/fnm/node-versions", "/installation/bin")] {
            let v = (try? FileManager.default.contentsOfDirectory(atPath: base)) ?? []
            c += v.sorted { $0.compare($1, options: .numeric) == .orderedDescending }.map { base + "/" + $0 + resto }
        }
        return c
    }

    public static func ejecutable(_ f: String?) -> Bool {
        guard let f = f, f.hasPrefix("/") else { return false }
        var dir: ObjCBool = false
        return FileManager.default.fileExists(atPath: f, isDirectory: &dir) && !dir.boolValue && FileManager.default.isExecutableFile(atPath: f)
    }

    static var ultimaConsulta = [String: Date]()
    static let llave = NSLock()

    /// Busca un programa en la ruta elegida a mano, en las carpetas conocidas, en el PATH y, si no aparece,
    /// le pregunta a la terminal del usuario (como mucho una vez cada diez minutos).
    public static func buscarPrograma(_ nombre: String, manual: String?) -> String? {
        if ejecutable(manual) { return manual }
        let path = (ProcessInfo.processInfo.environment["PATH"] ?? "").split(separator: ":").map(String.init)
        for d in carpetas() + path where ejecutable(d + "/" + nombre) { return d + "/" + nombre }
        llave.lock()
        let hace = ultimaConsulta[nombre].map { -$0.timeIntervalSinceNow } ?? .infinity
        if hace >= 600 { ultimaConsulta[nombre] = Date() }
        llave.unlock()
        return hace >= 600 ? preguntarTerminal(nombre) : nil
    }

    static func preguntarTerminal(_ nombre: String) -> String? {
        guard let pw = getpwuid(getuid()), let sh = pw.pointee.pw_shell else { return nil }
        let shell = String(cString: sh)
        guard ["zsh", "bash"].contains((shell as NSString).lastPathComponent), ejecutable(shell) else { return nil }
        let s = correr(shell, ["-ilc", "printf '\\n<<%s>>\\n' \"$(command -v \(nombre))\""], carpeta: casa, entorno: ProcessInfo.processInfo.environment, segundos: 10)
        let f = buscar("<<(/[^>\\n]*)>>", s.texto).last?[1]
        return ejecutable(f) ? f : nil
    }

    /// Entorno para llamar a un programa oficial: sin claves de API y con su carpeta en el PATH.
    public static func entorno(para exe: String, _ extra: [String: String] = [:]) -> [String: String] {
        var e = ProcessInfo.processInfo.environment
        for k in clavesDeApi { e[k] = nil }
        let previo = (e["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin").split(separator: ":").map(String.init)
        var visto = Set<String>()
        e["PATH"] = ([(exe as NSString).deletingLastPathComponent] + carpetas() + previo).filter { visto.insert($0).inserted }.joined(separator: ":")
        for (k, v) in extra { e[k] = v }
        return e
    }

    static func armar(_ exe: String, _ args: [String], _ carpeta: String?, _ entorno: [String: String]) -> Process {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: exe); p.arguments = args; p.environment = entorno
        if let c = carpeta { p.currentDirectoryURL = URL(fileURLWithPath: c) }
        return p
    }

    public static func correr(_ exe: String, _ args: [String], carpeta: String?, entorno: [String: String], segundos: Double) -> Salida {
        let p = armar(exe, args, carpeta, entorno)
        let o = Pipe(), e = Pipe()
        p.standardInput = FileHandle.nullDevice; p.standardOutput = o; p.standardError = e
        let fin = DispatchSemaphore(value: 0)
        p.terminationHandler = { _ in fin.signal() }
        var r = Salida()
        do { try p.run() } catch { r.errores = "no arrancó"; return r }
        let lo = Lector(o.fileHandleForReading), le = Lector(e.fileHandleForReading)
        let vencio = fin.wait(timeout: .now() + segundos) == .timedOut
        if vencio { matar(p) }
        r.texto = lo.todo(3); r.errores = le.todo(3)
        r.codigo = vencio || p.isRunning ? -1 : p.terminationStatus
        return r
    }

    /// Termina solo el proceso que abrió el widget, con sus hijos.
    static func matar(_ p: Process) {
        guard p.isRunning else { return }
        let todos = descendientes(p.processIdentifier) + [p.processIdentifier]
        for x in todos { kill(x, SIGTERM) }
        for _ in 0..<20 where p.isRunning { usleep(50_000) }
        if p.isRunning { for x in todos { kill(x, SIGKILL) } }
    }

    static func descendientes(_ pid: Int32, _ nivel: Int = 0) -> [Int32] {
        guard nivel < 5 else { return [] }
        let q = Process(); let o = Pipe()
        q.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep"); q.arguments = ["-P", String(pid)]
        q.standardOutput = o; q.standardError = FileHandle.nullDevice; q.standardInput = FileHandle.nullDevice
        guard (try? q.run()) != nil else { return [] }
        let t = String(decoding: o.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        q.waitUntilExit()
        let hijos = t.split(separator: "\n").compactMap { Int32($0) }
        return hijos.flatMap { descendientes($0, nivel + 1) } + hijos
    }
}

/// Lee una salida en segundo plano, para que el programa nunca se trabe por tenerla llena.
final class Lector {
    private var datos = Data()
    private let llave = NSLock(), fin = DispatchSemaphore(value: 0)
    init(_ h: FileHandle) {
        Thread.detachNewThread { [self] in
            while true {
                let d = h.availableData
                if d.isEmpty { break }
                llave.lock(); datos.append(d); llave.unlock()
            }
            fin.signal()
        }
    }
    func todo(_ segundos: Double) -> String {
        _ = fin.wait(timeout: .now() + segundos)
        llave.lock(); defer { llave.unlock() }
        return String(decoding: datos, as: UTF8.self)
    }
}
