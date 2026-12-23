import AppKit
import Nucleo
import SwiftUI

/// Recibe el primer clic aunque el widget no sea la ventana activa.
final class Alojada<V: View>: NSHostingView<V> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// El widget flotante: no roba el foco, se arrastra de cualquier parte y recuerda su lugar.
final class Panel: NSPanel {
    private let motor: Motor, vista: Alojada<Flotante>, armarMenu: () -> NSMenu, tarjeta: () -> Tarjeta
    private var toque: (mouse: NSPoint, origen: NSPoint)?, moviendo = false

    init(_ m: Motor, tarjeta t: @escaping () -> Tarjeta, menu: @escaping () -> NSMenu) {
        motor = m; armarMenu = menu; tarjeta = t; vista = Alojada(rootView: Flotante(tarjeta: t()))
        super.init(contentRect: NSRect(x: 0, y: 0, width: 324, height: 200), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        title = "Uso IA"; isOpaque = false; backgroundColor = .clear; hasShadow = true
        hidesOnDeactivate = false; isReleasedWhenClosed = false; becomesKeyOnlyIfNeeded = true; animationBehavior = .none
        appearance = NSAppearance(named: .darkAqua)
        collectionBehavior = [.canJoinAllSpaces, .ignoresCycle, .fullScreenNone]
        contentView = vista
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            DispatchQueue.main.async { self?.ubicar() }
        }
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    func dibujar() {
        level = motor.config.siempreArriba ? .floating : .normal
        vista.rootView = Flotante(tarjeta: tarjeta())
        vista.layoutSubtreeIfNeeded()
        let t = vista.fittingSize
        if t != frame.size && t.width > 0 { setContentSize(t); invalidateShadow() }
        ubicar()
    }

    private func ubicar() {
        if moviendo { return }
        let c = motor.config
        guard let p = NSScreen.screens.first(where: { $0.localizedName == c.pantalla }) ?? NSScreen.screens.first else { return }
        let a = p.visibleFrame, t = frame.size
        var x = c.rincon.hasSuffix("derecha") ? a.maxX - t.width - c.dx : a.minX + c.dx
        var y = c.rincon.hasPrefix("abajo") ? a.minY + c.dy : a.maxY - t.height - c.dy
        x = max(a.minX, min(x, a.maxX - t.width)); y = max(a.minY, min(y, a.maxY - t.height))
        let o = NSPoint(x: x.rounded(), y: y.rounded())
        if o != frame.origin { setFrameOrigin(o) }
    }

    override func sendEvent(_ ev: NSEvent) {
        switch ev.type {
        case .rightMouseDown: abrirMenu(ev); return
        case .leftMouseDown:
            if ev.modifierFlags.contains(.control) { abrirMenu(ev); return }
            toque = (NSEvent.mouseLocation, frame.origin); moviendo = false
        case .leftMouseDragged:
            if let t = toque {
                let m = NSEvent.mouseLocation, dx = m.x - t.mouse.x, dy = m.y - t.mouse.y
                if !moviendo && abs(dx) + abs(dy) < 4 { return }
                moviendo = true
                setFrameOrigin(NSPoint(x: t.origen.x + dx, y: t.origen.y + dy))
                return
            }
        case .leftMouseUp:
            toque = nil
            if moviendo { moviendo = false; recordar(); ubicar(); return }
        default: break
        }
        super.sendEvent(ev)
    }

    private func abrirMenu(_ ev: NSEvent) {
        toque = nil
        let lugar = vista.convert(ev.locationInWindow, from: nil), m = armarMenu()
        // Fuera del manejo del clic: si no, el menú se cierra apenas se suelta el botón.
        DispatchQueue.main.async { [weak self] in
            guard let s = self else { return }
            NSApp.activate(ignoringOtherApps: true)
            m.popUp(positioning: nil, at: lugar, in: s.vista)
        }
    }

    /// Recuerda el lugar respecto del rincón más cercano, para que aguante cambios de tamaño y de resolución.
    private func recordar() {
        let c = motor.config, r = frame
        let centro = NSPoint(x: r.midX, y: r.midY)
        guard let p = NSScreen.screens.first(where: { $0.frame.contains(centro) }) ?? screen ?? NSScreen.main else { return }
        let a = p.visibleFrame, der = r.midX > a.midX, aba = r.midY < a.midY
        // Cerca del borde, se acomoda solo a una distancia prolija.
        func iman(_ d: CGFloat) -> Double { d < 32 ? 16 : Double(d) }
        c.pantalla = p.localizedName; c.rincon = (aba ? "abajo" : "arriba") + "-" + (der ? "derecha" : "izquierda")
        c.dx = iman(der ? a.maxX - r.maxX : r.minX - a.minX); c.dy = iman(aba ? r.minY - a.minY : a.maxY - r.maxY)
        c.guardar()
    }
}
