import SwiftUI

struct Boton: ButtonStyle {
    enum Tipo { case principal, tranquilo, aviso }
    var tipo = Tipo.principal
    @Environment(\.paleta) private var c
    @Environment(\.isEnabled) private var activo

    func makeBody(configuration: Configuration) -> some View {
        let (fondo, texto): (Color, Color) = switch tipo {
        case .principal: (c.acento, c.sobre)
        case .tranquilo: (c.tarjeta, c.tinta)
        case .aviso: (c.avisoBoton, c.avisoTexto)
        }
        configuration.label
            .font(.texto(16, .fuerte))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 20).padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 50)
            .foregroundStyle(texto)
            .background(fondo, in: .rect(cornerRadius: 25))
            .contentShape(.rect)
            .opacity(activo ? (configuration.isPressed ? 0.75 : 1) : 0.45)
    }
}

struct Enlazado: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.texto(16, .semi)).underline()
            .frame(minHeight: 44).contentShape(.rect)
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

struct Interruptor: ToggleStyle {
    @Environment(\.paleta) private var c

    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 14) {
                configuration.label.frame(maxWidth: .infinity, alignment: .leading)
                Circle().fill(c.tinta).frame(width: 22, height: 22).padding(6)
                    .frame(width: 58, alignment: configuration.isOn ? .trailing : .leading)
                    .background(configuration.isOn ? c.tarjeta : .clear, in: .capsule)
                    .overlay(Capsule().strokeBorder(c.tinta, lineWidth: 2))
                    .animation(.snappy(duration: 0.25), value: configuration.isOn)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

/// Fila con título, detalle y un valor a la derecha.
struct Fila<Valor: View>: View {
    let titulo: String
    var detalle: String?
    var ultima = false
    @ViewBuilder var valor: Valor
    @Environment(\.paleta) private var c

    var body: some View {
        HStack(spacing: 14) {
            Rotulo(titulo: titulo, detalle: detalle).frame(maxWidth: .infinity, alignment: .leading)
            valor.font(.texto(16, .fuerte)).multilineTextAlignment(.trailing).monospacedDigit()
        }
        .modifier(Renglon(ultima: ultima))
    }
}

struct Rotulo: View {
    let titulo: String
    var detalle: String?
    @Environment(\.paleta) private var c

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(titulo).font(.texto(16, .fuerte))
            if let detalle { Text(detalle).font(.texto(14)).foregroundStyle(c.suave) }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct Renglon: ViewModifier {
    var ultima = false
    @Environment(\.paleta) private var c

    func body(content: Content) -> some View {
        content
            .padding(.vertical, 11)
            .frame(minHeight: 60)
            .overlay(alignment: .bottom) { if !ultima { c.linea.frame(height: 1) } }
    }
}

struct Contador: View {
    let tiempo: TimeInterval
    var tamano: CGFloat = 70

    var body: some View {
        let p = Formato.partes(tiempo)
        let chica = Font.custom("WixMadeforDisplay-Bold", size: tamano * 0.45, relativeTo: .largeTitle)
        (Text("\(p.h)") + Text(" h ").font(chica) + Text("\(p.min)") + Text(" min").font(chica))
            .font(.titular(tamano))
            .monospacedDigit()
            .lineLimit(1).minimumScaleFactor(0.5)
            .accessibilityLabel(Formato.duracion(tiempo))
    }
}

/// La noche de un vistazo: líneas donde se movió el iPhone, bandas claras despierto y huecos en las pausas.
struct Tira: View {
    let noche: Noche
    @Environment(\.paleta) private var c

    var body: some View {
        VStack(spacing: 6) {
            GeometryReader { g in
                let total = noche.fin.timeIntervalSince(noche.inicio)
                let x = { (f: Date) in g.size.width * f.timeIntervalSince(noche.inicio) / total }
                ZStack(alignment: .topLeading) {
                    c.tira
                    ForEach(noche.despertares) { d in
                        Color(hex: 0xffd9cd, a: 0.55).frame(width: max(3, x(d.fin) - x(d.inicio))).offset(x: x(d.inicio))
                    }
                    ForEach(noche.movimientos, id: \.self) { m in
                        Color(hex: 0xffd9cd).frame(width: 2).offset(x: x(m))
                    }
                    ForEach(noche.pausas, id: \.inicio) { p in
                        c.marca.frame(width: max(1, x(p.fin ?? noche.fin) - x(p.inicio))).offset(x: x(p.inicio))
                    }
                }
            }
            .frame(height: 56).clipShape(.rect(cornerRadius: 14))
            .accessibilityElement()
            .accessibilityLabel("Movimientos del iPhone durante la noche: \(noche.movimientos.count). Ratos despierto: \(noche.despertares.count)")
            HStack {
                Text(Formato.hora(noche.inicio))
                Spacer()
                Text(Formato.hora(noche.fin))
            }
            .font(.texto(16, .fuerte)).monospacedDigit()
        }
    }
}

struct Datos: View {
    let noche: Noche
    let alReintentar: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            if let a = noche.movimientos.first, let b = noche.movimientos.last, a != b {
                Fila(titulo: "iPhone quieto", detalle: "Cada línea es un movimiento") {
                    Text("\(Formato.hora(a)) a \(Formato.hora(b))")
                }
            }
            if !noche.despertares.isEmpty {
                Fila(titulo: "Despierto, estimado", detalle: "Caminaste o usaste el iPhone") {
                    Text(noche.despertares.map { "\(Formato.hora($0.inicio)) a \(Formato.hora($0.fin))" }.joined(separator: "\n"))
                }
            }
            if !noche.pausas.isEmpty {
                Fila(titulo: "En pausa, sin contar") {
                    Text(noche.pausas.map { "\(Formato.hora($0.inicio)) a \(Formato.hora($0.fin ?? noche.fin))" }.joined(separator: "\n"))
                }
            }
            if noche.enSalud {
                let n = noche.tramos.count
                Fila(titulo: "Guardado en Salud", detalle: "Como «En cama», \(n) \(n == 1 ? "muestra" : "muestras")") { EmptyView() }
            } else {
                Fila(titulo: "Sin guardar en Salud", detalle: "Se reintentará solo") {
                    Button("Guardar ya", action: alReintentar).buttonStyle(Enlazado())
                }
            }
            Fila(titulo: como.0, detalle: como.1, ultima: true) { EmptyView() }
        }
    }

    private var como: (String, String) {
        if noche.version > 0 { return ("Horas corregidas", "Las cambiaste a mano") }
        switch (noche.origen, noche.finEstimado) {
        case (_, true): return ("Final estimado", "No llegó la señal; se usó cuándo volvió a moverse el iPhone")
        case (.automatico, _): return ("Automático", "Empezó con el Enfoque Sueño")
        case (.estimado, _): return ("Inicio estimado", "No llegó la señal; se usó cuándo quedó quieto el iPhone")
        case (.manual, _): return ("Registrada a mano", "No usó la señal de inicio de Sueño")
        }
    }
}
