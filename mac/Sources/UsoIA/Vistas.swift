import Nucleo
import SwiftUI

/// Los mismos colores que la versión de Windows.
enum Estilo {
    static func c(_ h: UInt32) -> Color { Color(.sRGB, red: Double(h >> 16 & 255) / 255, green: Double(h >> 8 & 255) / 255, blue: Double(h & 255) / 255) }
    static let fondo = c(0x1A1C20), panel = c(0x23262B), borde = c(0x3A3E46), riel = c(0x3A3F48)
    static let texto = c(0xF4F5F7), suave = c(0xB9BFCA), tenue = c(0x9AA1AD), apagado = c(0x7D8490)
    static let bien = c(0x4CC38A), poco = c(0xF5B041), critico = c(0xFF6B6B), acento = c(0xF08A4B), acentoTexto = c(0x1B120C)

    /// El color depende siempre de lo que queda, se muestre lo usado o lo libre.
    static func segun(_ m: Medidor) -> Color { m.libre <= 10 ? critico : m.libre <= 25 ? poco : bien }
}

struct Boton: ButtonStyle {
    var fuerte = true, e: CGFloat = 1
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12.5 * e, weight: fuerte ? .semibold : .regular))
            .foregroundColor(fuerte ? Estilo.acentoTexto : Estilo.texto)
            .padding(.horizontal, 14 * e).padding(.vertical, 6 * e)
            .background(RoundedRectangle(cornerRadius: 7 * e).fill(fuerte ? Estilo.acento : Estilo.c(0x30343B)))
            .overlay(RoundedRectangle(cornerRadius: 7 * e).strokeBorder(fuerte ? Estilo.acento : Estilo.c(0x4A4F59)))
            .opacity(configuration.isPressed ? 0.7 : 1).contentShape(Rectangle())
    }
}

/// Botón de ícono, con nombre para VoiceOver.
struct Icono: View {
    let simbolo: String, nombre: String, e: CGFloat, accion: () -> Void
    @State private var encima = false
    var body: some View {
        Button(action: accion) {
            Image(systemName: simbolo).font(.system(size: 11.5 * e, weight: .medium)).foregroundColor(encima ? .white : Estilo.suave)
                .frame(width: 26 * e, height: 24 * e)
                .background(RoundedRectangle(cornerRadius: 6 * e).fill(encima ? Estilo.riel : .clear)).contentShape(Rectangle())
        }
        .buttonStyle(.plain).onHover { encima = $0 }.help(nombre).accessibilityLabel(nombre)
    }
}

struct Barra: View {
    let pct: Int, color: Color, alto: CGFloat
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Estilo.riel)
                if pct > 0 { Capsule().fill(color).frame(width: max(alto, g.size.width * CGFloat(pct) / 100)) }
            }
        }.frame(height: alto)
    }
}

/// La tarjeta con el detalle: es el widget flotante y también lo que se abre desde la barra de menú.
struct Tarjeta: View {
    let motor: Motor, ahora: Date
    var ajustes: () -> Void, ocultar: (() -> Void)?
    private var e: CGFloat { CGFloat(motor.config.escala) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            seccion("Claude", motor.claude, claude: true)
            if motor.config.gpt == true {
                Rectangle().fill(Estilo.borde).frame(height: 1).padding(.vertical, 12 * e)
                seccion("GPT", motor.codex, claude: false)
            }
        }
        .frame(width: 292 * e).padding(.horizontal, 16 * e).padding(.top, 13 * e).padding(.bottom, 14 * e)
        .fixedSize()
    }

    private func t(_ s: String, _ tam: CGFloat, _ c: Color, _ fuerte: Bool = false) -> some View {
        Text(s).font(.system(size: tam * e, weight: fuerte ? .semibold : .regular)).foregroundColor(c)
    }

    @ViewBuilder private func seccion(_ nombre: String, _ l: Lectura, claude: Bool) -> some View {
        HStack(spacing: 7 * e) {
            t(nombre, 14, Estilo.texto, true)
            if let p = l.plan { t(p, 12, Estilo.tenue) }
            Spacer(minLength: 0)
            if claude {
                HStack(spacing: 0) {
                    Icono(simbolo: "arrow.clockwise", nombre: T("Refresh now", "Actualizar ahora"), e: e, accion: motor.refrescarAMano)
                    Icono(simbolo: "gearshape", nombre: T("Settings", "Ajustes"), e: e, accion: ajustes)
                    if let o = ocultar { Icono(simbolo: "xmark", nombre: T("Hide (the icon stays in the menu bar)", "Ocultar (queda el ícono en la barra de menú)"), e: e, accion: o) }
                }.padding(.vertical, -3 * e).padding(.trailing, -6 * e)
            }
        }
        if l.hayDatos {
            ForEach(Array(l.medidores.enumerated()), id: \.offset) { _, m in fila(l, m) }
            let avisa = (l.estado != .ok && l.estado != .cargando) || l.viejo(ahora, motor.config.intervalo)
            t(Mensajes.pie(l, ahora, motor.config.intervalo) + (motor.leyendo ? T("  ·  checking…", "  ·  consultando…") : ""), 11, avisa ? Estilo.poco : Estilo.tenue).padding(.top, 10 * e)
        } else {
            let cargando = l.estado == .cargando || l.estado == .ok
            t(motor.esperando ? T("Finish in the Terminal window that opened", "Terminá en la Terminal que se abrió") : Mensajes.titulo(cargando ? .cargando : l.estado, claude: claude), 13, cargando ? Estilo.suave : Estilo.texto, !cargando).padding(.top, 9 * e)
            if !cargando && !motor.esperando {
                t(Mensajes.detalle(l.estado, claude: claude), 12, Estilo.suave).fixedSize(horizontal: false, vertical: true).padding(.top, 3 * e)
                if let b = Mensajes.boton(l.estado) {
                    Button(b) { motor.resolver(claude: claude) }.buttonStyle(Boton(e: e)).padding(.top, 10 * e)
                }
            }
        }
    }

    private func fila(_ l: Lectura, _ m: Medidor) -> some View {
        let renovado = m.renovado(ahora), dudoso = renovado || l.viejo(ahora, motor.config.intervalo), libre = motor.config.libre
        let v = Medidas.mostrar(m, libre: libre), sinDato = T("no data", "sin dato"), resto = Mensajes.resto(libre)
        return VStack(alignment: .leading, spacing: 5 * e) {
            HStack(alignment: .firstTextBaseline, spacing: 5 * e) {
                t(m.nombre, 12.5, Estilo.suave).lineLimit(1)
                Spacer(minLength: 8 * e)
                // "queda 63 %" en español, "63% left" en inglés.
                if !renovado && !Idioma.ingles { t(resto, 11.5, Estilo.tenue) }
                t(renovado ? sinDato : "\(v)" + T("%", " %"), renovado ? 12.5 : 16, dudoso ? Estilo.apagado : Estilo.texto, true).monospacedDigit()
                if !renovado && Idioma.ingles { t(resto, 11.5, Estilo.tenue) }
            }
            Barra(pct: renovado ? 0 : v, color: dudoso ? Estilo.apagado : Estilo.segun(m), alto: 8 * e)
            t(Mensajes.renovacion(m, ahora), 11, Estilo.tenue)
        }
        .padding(.top, 11 * e)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(m.nombre + ": " + (renovado ? sinDato : Mensajes.porcentaje(v, libre: libre)) + ". " + Mensajes.renovacion(m, ahora))
    }
}

/// La tarjeta con su marco, para el widget flotante.
struct Flotante: View {
    let tarjeta: Tarjeta
    var body: some View {
        let r = RoundedRectangle(cornerRadius: 14, style: .continuous)
        tarjeta.background(r.fill(Estilo.fondo.opacity(tarjeta.motor.config.fondo))).overlay(r.strokeBorder(Estilo.borde))
    }
}
