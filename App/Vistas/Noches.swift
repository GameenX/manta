import SwiftUI

struct Noches: View {
    @AppStorage("rango") private var rango = 7
    @Environment(\.paleta) private var c
    @Environment(\.ahora) private var ahora
    @Environment(Registro.self) private var registro
    @Environment(Navegacion.self) private var nav

    /// El eje cubre doce horas y empieza la hora anterior a la de acostarse.
    private var ejeInicio: Int { (registro.estado.ajustes.acostarse / 60 + 23) % 24 }

    var body: some View {
        let filas = registro.estado.filas(rango, ahora)
        let m = media(filas)
        VStack(alignment: .leading, spacing: 0) {
            Titulo("Noches")
            if m.noches == 0 {
                Entradilla("Aún no hay ninguna. La primera aparecerá aquí cuando te levantes.")
            } else {
                Entradilla("De media, \(Text(Formato.duracion(m.duracion)).font(.texto(16, .fuerte)).foregroundStyle(c.tinta)) en cama en \(m.noches == 1 ? "la última noche registrada" : "las últimas \(m.noches) noches registradas").")
                selector.padding(.top, 16)
                eje.padding(.top, 18)
                ForEach(filas) { fila in
                    Button {
                        nav.hoja = fila.noche.map { .noche($0.id) } ?? .anadir(fila.clave)
                    } label: { renglon(fila) }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var selector: some View {
        HStack(spacing: 0) {
            ForEach([7, 14], id: \.self) { n in
                Button { rango = n } label: {
                    Text("\(n) noches").font(.texto(15, .semi))
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .foregroundStyle(rango == n ? c.sobre : c.tinta)
                        .background(rango == n ? c.acento : .clear, in: .capsule)
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(rango == n ? .isSelected : [])
            }
        }
        .padding(3).background(c.tarjeta, in: .capsule)
    }

    private var eje: some View {
        HStack(spacing: 8) {
            Color.clear.frame(width: 58, height: 1)
            HStack(spacing: 0) {
                ForEach(0..<4, id: \.self) { i in
                    Text(String(format: "%02d", (ejeInicio + i * 3) % 24))
                        .frame(maxWidth: .infinity, alignment: .leading).offset(x: -8)
                }
            }
            .font(.texto(13)).foregroundStyle(c.suave).monospacedDigit()
            Color.clear.frame(width: 62, height: 1)
        }
        .accessibilityHidden(true)
    }

    private func renglon(_ fila: FilaNoche) -> some View {
        HStack(spacing: 8) {
            Text(Formato.diaCorto(fila.clave)).font(.texto(14, .semi)).frame(width: 58, alignment: .leading)
            pista(fila).frame(height: 26)
            Text(fila.noche.map { Formato.corta($0.duracion) } ?? "Añadir")
                .font(.texto(14, .fuerte)).monospacedDigit().frame(width: 62, alignment: .trailing)
        }
        .lineLimit(1).minimumScaleFactor(0.7)
        .frame(minHeight: 46)
        .contentShape(.rect)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(fila.noche.map {
            "\(Formato.noche(fila.clave)), \(Formato.duracion($0.duracion)), de \(Formato.hora($0.inicio)) a \(Formato.hora($0.fin))"
        } ?? "\(Formato.noche(fila.clave)), sin registro. Añadir")
    }

    private func pista(_ fila: FilaNoche) -> some View {
        GeometryReader { g in
            let origen = Calendar.current.enNoche(fila.clave, minutos: ejeInicio * 60)
            let x = { (f: Date) in g.size.width * min(1, max(0, f.timeIntervalSince(origen) / (12 * 3600))) }
            ZStack(alignment: .leading) {
                HStack(spacing: 0) {
                    ForEach(0..<4, id: \.self) { _ in
                        c.linea.frame(width: 1).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                if let n = fila.noche {
                    ZStack(alignment: .leading) {
                        c.rango
                        c.bordeRango.frame(width: 7)
                    }
                    .frame(width: max(8, x(n.fin) - x(n.inicio))).clipShape(.rect(cornerRadius: 8))
                    .padding(.vertical, 3).offset(x: min(x(n.inicio), g.size.width - 8))
                    ForEach(n.pausas, id: \.inicio) { p in
                        c.fondo.frame(width: max(1, x(p.fin ?? n.fin) - x(p.inicio)))
                            .padding(.vertical, 3).offset(x: x(p.inicio))
                    }
                } else {
                    Text("Sin registro").font(.texto(14, .semi)).foregroundStyle(c.suave).padding(.leading, 8)
                }
            }
        }
    }
}
