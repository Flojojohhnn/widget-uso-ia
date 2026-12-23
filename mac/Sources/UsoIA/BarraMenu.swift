import AppKit
import Nucleo

/// Lo que se ve arriba, en la barra de menú: un medidor chico o la tira completa.
@MainActor
enum Tira {
    private static func color(_ h: UInt32) -> NSColor { NSColor(srgbRed: CGFloat(h >> 16 & 255) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1) }
    private enum Pieza { case texto(String, NSColor, Bool), barra(Int, NSColor), hueco(CGFloat) }

    static func imagen(_ m: Motor) -> NSImage {
        let ahora = Date(); var p: [Pieza] = []
        tramo(&p, m.config.enBarra && m.config.gpt == true ? "Claude" : nil, m.claude, m, ahora, completo: m.config.enBarra)
        if m.config.enBarra && m.config.gpt == true { p.append(.hueco(10)); tramo(&p, "GPT", m.codex, m, ahora, completo: true) }
        return dibujar(p)
    }

    private static func tramo(_ p: inout [Pieza], _ nombre: String?, _ l: Lectura, _ m: Motor, _ ahora: Date, completo: Bool) {
        if let n = nombre { p += [.texto(n, .labelColor, true), .hueco(6)] }
        guard l.hayDatos else {
            p.append(.barra(0, .clear)); p.append(.hueco(4))
            p.append(.texto(l.estado == .ok || l.estado == .cargando ? "…" : "!", .labelColor, true)); return
        }
        // En la tira entran las dos principales; un límite por modelo aparece solo si está por agotarse.
        var n = 0, primero = true
        for x in l.medidores {
            let principal = n < (completo ? 2 : 1) && !x.id.contains(":")
            if principal { n += 1 } else if !completo || x.libre > 25 { continue }
            if !primero { p.append(.hueco(8)) }
            primero = false
            let ren = x.renovado(ahora), dudoso = ren || l.viejo(ahora, m.config.intervalo), v = Medidas.mostrar(x, libre: m.config.libre)
            if completo { p += [.texto(x.corto, .secondaryLabelColor, false), .hueco(4)] }
            p += [.barra(ren ? 0 : v, dudoso ? .systemGray : x.libre <= 10 ? color(0xFF5A5A) : x.libre <= 25 ? color(0xF5A623) : color(0x34B87A)), .hueco(4),
                  .texto(ren ? "--" : "\(v)%", dudoso ? .secondaryLabelColor : .labelColor, true)]
        }
        if l.estado != .ok && l.estado != .cargando { p += [.hueco(4), .texto("!", color(0xF5A623), true)] }
    }

    private static func dibujar(_ piezas: [Pieza]) -> NSImage {
        let anchoBarra: CGFloat = 24
        func letra(_ s: String, _ c: NSColor, _ f: Bool) -> NSAttributedString {
            NSAttributedString(string: s, attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: f ? .semibold : .regular), .foregroundColor: c])
        }
        let ancho = piezas.reduce(CGFloat(0)) { a, x in
            switch x {
            case .texto(let s, let c, let f): return a + ceil(letra(s, c, f).size().width)
            case .barra: return a + anchoBarra
            case .hueco(let h): return a + h
            }
        }
        // Se dibuja cada vez que macOS lo pide: así los textos siguen el color claro u oscuro de la barra.
        return NSImage(size: NSSize(width: max(1, ancho), height: 18), flipped: false) { r in
            var x: CGFloat = 0
            for pieza in piezas {
                switch pieza {
                case .hueco(let h): x += h
                case .texto(let s, let c, let f):
                    let a = letra(s, c, f), t = a.size()
                    a.draw(at: NSPoint(x: x, y: (r.height - t.height) / 2)); x += ceil(t.width)
                case .barra(let v, let c):
                    let b = NSRect(x: x, y: r.midY - 3.5, width: anchoBarra, height: 7)
                    NSColor.labelColor.withAlphaComponent(0.25).setFill(); NSBezierPath(roundedRect: b, xRadius: 3.5, yRadius: 3.5).fill()
                    if v > 0 {
                        c.setFill()
                        NSBezierPath(roundedRect: NSRect(x: b.minX, y: b.minY, width: max(7, b.width * CGFloat(v) / 100), height: 7), xRadius: 3.5, yRadius: 3.5).fill()
                    }
                    x += anchoBarra
                }
            }
            return true
        }
    }

    static func resumen(_ m: Motor) -> String {
        let l = m.claude, ahora = Date()
        guard l.hayDatos else { return "Claude: " + Mensajes.titulo(l.estado == .ok ? .cargando : l.estado, claude: true) }
        return "Claude " + Mensajes.resto(m.config.libre) + ": " + l.medidores.prefix(2).map { $0.corto + " " + ($0.renovado(ahora) ? T("no data", "sin dato") : "\(Medidas.mostrar($0, libre: m.config.libre))%") }.joined(separator: ", ")
    }
}

/// Opción de menú con su acción.
final class Opcion: NSMenuItem {
    private let accion: () -> Void
    init(_ s: String, marcada: Bool = false, tecla: String = "", _ a: @escaping () -> Void) {
        accion = a
        super.init(title: s, action: #selector(tocar), keyEquivalent: tecla)
        target = self; state = marcada ? .on : .off
    }
    required init(coder: NSCoder) { fatalError() }
    @objc private func tocar() { accion() }
}
