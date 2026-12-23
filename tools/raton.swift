// Ayudante de las pruebas en Mac. Uso: raton marcos <app> | mover x y | tocar x y | derecho x y | bajar x y | arrastrar x1 y1 x2 y2
import AppKit
let a = CommandLine.arguments
func n(_ i: Int) -> Double { Double(a[i])! }
func ev(_ t: CGEventType, _ p: CGPoint, _ b: CGMouseButton = .left) { CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: p, mouseButton: b)?.post(tap: .cghidEventTap); usleep(40_000) }
switch a[1] {
case "marcos":
    let l = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
    for w in l where (w[kCGWindowOwnerName as String] as? String) == a[2] {
        let b = CGRect(dictionaryRepresentation: w[kCGWindowBounds as String] as! CFDictionary)!
        print(w[kCGWindowLayer as String] as? Int ?? -1, Int(b.minX), Int(b.minY), Int(b.width), Int(b.height))
    }
case "pantalla":
    let s = NSScreen.screens[0], v = s.visibleFrame
    print(Int(v.minX), Int(s.frame.height - v.maxY), Int(v.maxX), Int(s.frame.height - v.minY))
case "icono": _ = NSWorkspace.shared.icon(forFile: "/Applications/Safari.app").size // se cuelga si macOS no entrega íconos
case "mover": ev(.mouseMoved, CGPoint(x: n(2), y: n(3)))
case "tocar": let p = CGPoint(x: n(2), y: n(3)); ev(.mouseMoved, p); usleep(200_000); ev(.leftMouseDown, p); ev(.leftMouseUp, p)
case "derecho": let p = CGPoint(x: n(2), y: n(3)); ev(.mouseMoved, p); usleep(200_000); ev(.rightMouseDown, p, .right); ev(.rightMouseUp, p, .right)
case "bajar": // rueda del mouse, hasta el final
    ev(.mouseMoved, CGPoint(x: n(2), y: n(3)))
    for _ in 1...20 { CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: -100, wheel2: 0, wheel3: 0)?.post(tap: .cghidEventTap); usleep(20_000) }
case "arrastrar":
    ev(.mouseMoved, CGPoint(x: n(2), y: n(3))); usleep(200_000); ev(.leftMouseDown, CGPoint(x: n(2), y: n(3)))
    for i in 1...20 { let k = Double(i) / 20; ev(.leftMouseDragged, CGPoint(x: n(2) + (n(4) - n(2)) * k, y: n(3) + (n(5) - n(3)) * k)) }
    ev(.leftMouseUp, CGPoint(x: n(4), y: n(5)))
default: exit(2)
}
