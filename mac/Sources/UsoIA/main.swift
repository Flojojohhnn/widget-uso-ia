import AppKit
import Nucleo
import SwiftUI

/// Une las partes: ícono de la barra de menú, widget flotante, detalle y ajustes.
@MainActor
final class App: NSObject, NSApplicationDelegate {
    private let motor = Motor(Config.cargar())
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let detalle = NSPopover()
    private var panel: Panel!, ventanaAjustes: NSWindow?, vistaAjustes: NSHostingView<Ajustes>?
    /// El usuario quiere ver el widget flotante.
    private var querido = true
    private var actividad: NSObjectProtocol?

    func applicationDidFinishLaunching(_ n: Notification) {
        signal(SIGPIPE, SIG_IGN)
        // Sin esto macOS duerme a la app cuando solo está en la barra de menú y el dato queda viejo.
        actividad = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Actualizar el uso cada pocos minutos")
        menuPrincipal()
        panel = Panel(motor, tarjeta: { [unowned self] in tarjeta(true) }, menu: { [unowned self] in menu() })
        if let b = item.button { b.target = self; b.action = #selector(tocarItem); b.sendAction(on: [.leftMouseUp, .rightMouseUp]) }
        detalle.behavior = .transient; detalle.appearance = NSAppearance(named: .darkAqua)
        motor.alCambiar.append { [weak self] in self?.dibujar() }
        dibujar(); motor.arrancar()
        if CommandLine.arguments.contains("--ajustes") { abrirAjustes() }
    }

    /// Volver a abrir la app la trae de vuelta: sirve si el ícono no entra en la barra de menú.
    func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows f: Bool) -> Bool {
        if motor.config.enBarra { abrirAjustes() } else { querido = true; dibujar() }
        return false
    }

    private func tarjeta(_ flotando: Bool) -> Tarjeta {
        Tarjeta(motor: motor, ahora: Date(), ajustes: { [weak self] in self?.abrirAjustes() }, ocultar: flotando ? { [weak self] in self?.mostrar(false) } : nil)
    }

    private func mostrar(_ si: Bool) { querido = si; dibujar() }

    private func dibujar() {
        item.button?.image = Tira.imagen(motor); item.button?.toolTip = Tira.resumen(motor)
        item.button?.setAccessibilityLabel(Tira.resumen(motor))
        if !motor.config.enBarra && querido { panel.dibujar(); if !panel.isVisible { panel.orderFrontRegardless() } } else { panel.orderOut(nil) }
        if detalle.isShown { ponerDetalle() }
        ventanaAjustes?.title = "Uso IA: " + T("settings", "ajustes")
        if let v = ventanaAjustes, let h = vistaAjustes, v.isVisible {
            DispatchQueue.main.async { [weak self] in self?.acomodarAjustes(v, h) }
        }
    }

    /// La ventana toma el alto justo; si no entra en la pantalla, el contenido se desplaza.
    private func acomodarAjustes(_ v: NSWindow, _ h: NSHostingView<Ajustes>) {
        let t = h.fittingSize, titulo = v.frame.height - v.contentLayoutRect.height
        guard t.height > 0 else { return }
        if h.frame.size != t { h.setFrameSize(t) }
        let visible = min(t.height, ((v.screen ?? NSScreen.main)?.visibleFrame.height ?? .infinity) - titulo)
        guard abs(visible - v.contentLayoutRect.height) > 0.5 else { return }
        var f = v.frameRect(forContentRect: NSRect(x: 0, y: 0, width: t.width, height: visible)); f.origin = NSPoint(x: v.frame.minX, y: v.frame.maxY - f.height)
        if let a = (v.screen ?? NSScreen.main)?.visibleFrame, f.minY < a.minY { f.origin.y = a.minY }
        v.setFrame(f, display: true)
    }

    private func ponerDetalle() {
        let v = NSHostingController(rootView: tarjeta(false).background(Estilo.fondo))
        v.view.layoutSubtreeIfNeeded(); detalle.contentSize = v.view.fittingSize; detalle.contentViewController = v
    }

    @objc private func tocarItem() {
        guard let b = item.button else { return }
        let ev = NSApp.currentEvent
        if ev?.type == .rightMouseUp || ev?.modifierFlags.contains(.control) == true {
            let m = menu(); m.popUp(positioning: nil, at: NSPoint(x: 0, y: b.bounds.maxY + 5), in: b); return
        }
        if !motor.config.enBarra { mostrar(!panel.isVisible); return }
        if detalle.isShown { detalle.performClose(nil); return }
        ponerDetalle(); NSApp.activate(ignoringOtherApps: true)
        detalle.show(relativeTo: b.bounds, of: b, preferredEdge: .minY)
    }

    private func menu() -> NSMenu {
        let m = NSMenu(), c = motor.config
        func cambiar(_ f: @escaping () -> Void) -> () -> Void { { [weak self] in f(); c.guardar(); self?.mostrar(true) } }
        m.addItem(Opcion(T("Refresh now", "Actualizar ahora")) { [weak self] in self?.motor.refrescarAMano() })
        if !c.enBarra { m.addItem(Opcion(panel.isVisible ? T("Hide", "Ocultar") : T("Show", "Mostrar")) { [weak self] in guard let s = self else { return }; s.mostrar(!s.panel.isVisible) }) }
        m.addItem(.separator())
        m.addItem(Opcion(T("Floating on the desktop", "Flotando en el escritorio"), marcada: !c.enBarra, cambiar { c.enBarra = false }))
        m.addItem(Opcion(T("In the menu bar", "En la barra de menú"), marcada: c.enBarra, cambiar { c.enBarra = true }))
        m.addItem(.separator())
        m.addItem(Opcion(T("Show what's left", "Mostrar lo que queda"), marcada: c.libre, cambiar { c.libre = true }))
        m.addItem(Opcion(T("Show what's used", "Mostrar lo usado"), marcada: !c.libre, cambiar { c.libre = false }))
        m.addItem(.separator())
        m.addItem(Opcion(T("Settings…", "Ajustes…")) { [weak self] in self?.abrirAjustes() })
        m.addItem(.separator())
        // Cada idioma con su propio nombre, para encontrarlo aunque no se entienda el resto.
        m.addItem(Opcion("English", marcada: c.ingles) { [weak self] in self?.motor.cambiarIdioma(ingles: true) })
        m.addItem(Opcion("Español", marcada: !c.ingles) { [weak self] in self?.motor.cambiarIdioma(ingles: false) })
        m.addItem(.separator())
        m.addItem(Opcion(T("Exit", "Salir")) { NSApp.terminate(nil) })
        return m
    }

    private func abrirAjustes() {
        if detalle.isShown { detalle.performClose(nil) }
        if ventanaAjustes == nil {
            let h = NSHostingView(rootView: Ajustes(motor: motor, aplicar: { [weak self] in self?.querido = true; self?.dibujar() }))
            let v = NSWindow(contentRect: NSRect(origin: .zero, size: h.fittingSize), styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
            v.isReleasedWhenClosed = false; v.appearance = NSAppearance(named: .darkAqua)
            v.backgroundColor = NSColor(Estilo.fondo); v.titlebarAppearsTransparent = true
            let s = NSScrollView(); s.hasVerticalScroller = true; s.autohidesScrollers = true; s.drawsBackground = false; s.documentView = h
            v.contentView = s; acomodarAjustes(v, h); s.contentView.scroll(to: .zero); v.center(); v.title = "Uso IA: " + T("settings", "ajustes"); ventanaAjustes = v; vistaAjustes = h
        }
        NSApp.activate(ignoringOtherApps: true)
        ventanaAjustes?.makeKeyAndOrderFront(nil)
    }

    /// No se ve (la app no aparece en el Dock), pero hace andar ⌘W y ⌘Q en Ajustes.
    private func menuPrincipal() {
        let raiz = NSMenu(), i = NSMenuItem(), m = NSMenu()
        m.addItem(Opcion("Cerrar ventana", tecla: "w") { NSApp.keyWindow?.performClose(nil) })
        m.addItem(Opcion("Salir de Uso IA", tecla: "q") { NSApp.terminate(nil) })
        i.submenu = m; raiz.addItem(i); NSApp.mainMenu = raiz
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared, delegado = App()
    app.delegate = delegado
    app.setActivationPolicy(.accessory)
    withExtendedLifetime(delegado) { app.run() }
}
