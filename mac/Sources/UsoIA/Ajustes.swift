import AppKit
import Nucleo
import SwiftUI

/// Fila de opciones donde queda marcada una sola.
struct Opciones: View {
    let textos: [String], elegida: Int, columnas: Int, cambio: (Int) -> Void
    init(_ t: [String], _ e: Int, columnas: Int? = nil, _ c: @escaping (Int) -> Void) { textos = t; elegida = e; self.columnas = columnas ?? t.count; cambio = c }
    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(stride(from: 0, to: textos.count, by: columnas)), id: \.self) { f in
                HStack(spacing: 0) {
                    ForEach(f..<min(f + columnas, textos.count), id: \.self) { i in
                        Button { cambio(i) } label: {
                            Text(textos[i]).font(.system(size: 12.5, weight: i == elegida ? .semibold : .regular)).lineLimit(1)
                                .foregroundColor(i == elegida ? Estilo.acentoTexto : Estilo.c(0xD5D9E0)).frame(maxWidth: .infinity).padding(.vertical, 6)
                                .background(RoundedRectangle(cornerRadius: 6).fill(i == elegida ? Estilo.acento : .clear)).contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityAddTraits(i == elegida ? .isSelected : [])
                    }
                }
            }
        }
        .padding(2).background(RoundedRectangle(cornerRadius: 8).fill(Estilo.panel)).overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Estilo.borde))
    }
}

struct Ajustes: View {
    @ObservedObject var motor: Motor
    let aplicar: () -> Void
    @State private var alIniciar = Config.alIniciar
    @State private var aviso: String?
    private var c: Config { motor.config }
    private func listo(_ f: () -> Void) { f(); c.guardar(); aplicar(); motor.avisar() }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            titulo(T("Accounts", "Cuentas"))
            cuenta("Claude", motor.claude, claude: true)
            cuenta(T("GPT, via Codex", "GPT, por Codex"), motor.codex, claude: false)

            titulo(T("Where it shows", "Dónde se ve"))
            fila(T("Place", "Lugar")) { Opciones([T("Floating", "Flotando"), T("Menu bar", "Barra de menú")], c.enBarra ? 1 : 0) { i in listo { c.enBarra = i == 1 } } }
            if !c.enBarra {
                let r = ["arriba-izquierda", "arriba-derecha", "abajo-izquierda", "abajo-derecha"]
                fila(T("Corner", "Rincón")) {
                    Opciones([T("Top left", "Arriba, izquierda"), T("Top right", "Arriba, derecha"), T("Bottom left", "Abajo, izquierda"), T("Bottom right", "Abajo, derecha")], r.firstIndex(of: c.rincon) ?? 3, columnas: 2) { i in listo { c.rincon = r[i]; c.dx = 16; c.dy = 16 } }
                }
                nota(T("You can also drag it anywhere with the mouse.", "También lo podés arrastrar con el mouse a donde quieras."))
                llave(T("Always on top", "Siempre por encima"), c.siempreArriba) { v in listo { c.siempreArriba = v } }
            } else {
                nota(T("Click the numbers in the menu bar for details. If you don't see them, there may be no room: close another icon or pick Floating.", "Tocá los números de la barra de menú para ver el detalle. Si no aparecen, puede que no haya lugar: cerrá algún ícono o elegí Flotando."))
            }

            titulo(T("How it looks", "Cómo se ve"))
            fila(T("Bars show", "Las barras muestran")) { Opciones([T("What's left", "Lo que queda"), T("What's used", "Lo usado")], c.libre ? 0 : 1) { i in listo { c.libre = i == 0 } } }
            fila(T("Size", "Tamaño")) { Opciones([T("Small", "Chico"), "Normal", T("Large", "Grande")], c.escala < 0.95 ? 0 : c.escala > 1.1 ? 2 : 1) { i in listo { c.escala = [0.9, 1.0, 1.25][i] } } }
            if !c.enBarra { fila(T("Background", "Fondo")) { Opciones([T("Solid", "Lleno"), T("Soft", "Suave"), T("See-through", "Transparente")], c.fondo > 0.94 ? 0 : c.fondo > 0.8 ? 1 : 2) { i in listo { c.fondo = [1.0, 0.88, 0.76][i] } } } }

            titulo(T("General", "Funcionamiento"))
            fila(T("Language", "Idioma")) { Opciones(["English", "Español"], c.ingles ? 0 : 1) { i in motor.cambiarIdioma(ingles: i == 0) } }
            let mins = [3, 5, 10, 15]
            fila(T("Refresh every", "Actualizar cada")) { Opciones(mins.map { "\($0) min" }, mins.firstIndex(of: c.intervalo) ?? -1) { i in listo { c.intervalo = mins[i] } } }
            llave(T("Open at login", "Abrir al iniciar sesión"), alIniciar) { v in aviso = Config.ponerAlIniciar(v); alIniciar = Config.alIniciar }
            if let a = aviso { nota(a, Estilo.poco) }
        }
        .padding(EdgeInsets(top: 6, leading: 22, bottom: 20, trailing: 22)).frame(width: 500).fixedSize()
        .background(Estilo.fondo)
    }

    private func titulo(_ s: String) -> some View { Text(s).font(.system(size: 13, weight: .semibold)).foregroundColor(Estilo.acento).padding(.top, 14).padding(.bottom, 6) }
    private func nota(_ s: String, _ color: Color = Estilo.tenue) -> some View {
        Text(s).font(.system(size: 11.5)).foregroundColor(color).fixedSize(horizontal: false, vertical: true).padding(.vertical, 4)
    }
    private func fila<V: View>(_ s: String, @ViewBuilder _ v: () -> V) -> some View {
        HStack(spacing: 0) { Text(s).font(.system(size: 13)).foregroundColor(Estilo.texto).frame(width: 150, alignment: .leading); v().frame(maxWidth: .infinity, alignment: .trailing) }
            .frame(minHeight: 30).padding(.vertical, 4)
    }
    private func llave(_ s: String, _ v: Bool, _ f: @escaping (Bool) -> Void) -> some View {
        HStack { Text(s).font(.system(size: 13)).foregroundColor(Estilo.texto); Spacer(); interruptor(s, v, f) }.frame(minHeight: 30).padding(.vertical, 4)
    }
    private func interruptor(_ s: String, _ v: Bool, _ f: @escaping (Bool) -> Void) -> some View {
        Toggle(s, isOn: Binding(get: { v }, set: { f($0) })).toggleStyle(.switch).labelsHidden().tint(Estilo.acento)
    }

    private func cuenta(_ nombre: String, _ l: Lectura, claude: Bool) -> some View {
        let apagado = !claude && c.gpt != true
        var d = "", color = Estilo.suave
        if apagado { d = T("Off. Shows your ChatGPT plan limits as reported by Codex.", "Apagado. Muestra los límites de tu plan de ChatGPT que informa Codex.") }
        else if motor.esperando { d = T("Finish in the Terminal window that opened.", "Terminá en la Terminal que se abrió.") }
        else if l.estado == .ok { d = T("Connected. ", "Conectada. ") + Mensajes.pie(l, Date(), c.intervalo) + "."; color = Estilo.bien }
        else if l.estado == .cargando { d = T("Checking…", "Consultando…") }
        else { d = Mensajes.titulo(l.estado, claude: claude) + ". " + Mensajes.detalle(l.estado, claude: claude); color = Estilo.poco }
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(nombre + (l.plan.map { " " + $0 } ?? "")).font(.system(size: 13.5, weight: .semibold)).foregroundColor(Estilo.texto)
                Text(d).font(.system(size: 12)).foregroundColor(color).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if !apagado && !motor.esperando {
                if let b = Mensajes.boton(l.estado) { Button(b) { motor.resolver(claude: claude) }.buttonStyle(Boton()) }
                else if l.estado == .ok { Button(T("Switch account", "Cambiar cuenta")) { motor.entrar(claude: claude) }.buttonStyle(Boton(fuerte: false)) }
            }
            if !claude { interruptor(T("Show GPT", "Mostrar GPT"), c.gpt == true) { v in listo { c.gpt = v }; if v { motor.refrescar() } } }
        }
        .padding(EdgeInsets(top: 10, leading: 14, bottom: 11, trailing: 12))
        .background(RoundedRectangle(cornerRadius: 10).fill(Estilo.panel)).overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Estilo.borde))
        .padding(.bottom, 8)
    }
}
