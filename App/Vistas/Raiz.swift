import SwiftUI

enum Seccion: String, CaseIterable {
    case hoy = "Esta noche", noches = "Noches", automatico = "Automático"
}

enum Hoja: Identifiable, Equatable {
    case parar, noche(UUID), corregir(UUID), anadir(Date), atajos

    var id: String { "\(self)" }
}

struct Mensaje: Equatable {
    let id = UUID()
    let texto: String
    var antes: Estado?
    var despues: Estado?
}

@MainActor
@Observable
final class Navegacion {
    var seccion = Seccion.hoy
    var hoja: Hoja?
    var mensaje: Mensaje?

    func decir(_ texto: String) { mensaje = Mensaje(texto: texto) }

    /// Hace un cambio y ofrece deshacerlo.
    func conDeshacer(_ texto: String, _ r: Registro, _ cambio: () async -> Void) async {
        let antes = r.estado
        await cambio()
        mensaje = Mensaje(texto: texto, antes: antes, despues: r.estado)
    }
}

struct Raiz: View {
    let registro: Registro
    @State private var nav = Navegacion()
    @Environment(\.scenePhase) private var escena
    @Environment(\.accessibilityReduceMotion) private var sinMovimiento

    var body: some View {
        TimelineView(.everyMinute) { reloj in
            // max: al abrir una noche recién empezada, el reloj de la vista va hasta un minuto por detrás.
            contenido(max(registro.ahora(reloj.date), registro.ahora()))
        }
    }

    @ViewBuilder
    private func contenido(_ ahora: Date) -> some View {
        let fase = registro.estado.fase(ahora)
        let paleta = Paleta.de(fase)
        GeometryReader { g in
            ScrollView {
                Group {
                    switch nav.seccion {
                    case .hoy: EstaNoche(fase: fase)
                    case .noches: Noches()
                    case .automatico: Automatico()
                    }
                }
                .padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 12)
                .frame(maxWidth: .infinity, minHeight: g.size.height, alignment: .topLeading)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
            .id(nav.seccion)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { Barra(seccion: $nav.seccion) }
        .overlay(alignment: .bottom) { Aparte(mensaje: $nav.mensaje).padding(.bottom, 86) }
        .background {
            GeometryReader { g in
                paleta.fondo
                Cobertor()
                    .frame(width: g.size.width, height: g.size.height * 1.12)
                    .offset(y: g.size.height * (nav.seccion == .hoy ? Cobertor.altura(fase) : 1.03))
            }
            .ignoresSafeArea()
            .animation(sinMovimiento ? nil : .timingCurve(0.3, 0.7, 0.2, 1, duration: 1.6), value: fase)
            .animation(sinMovimiento ? nil : .timingCurve(0.3, 0.7, 0.2, 1, duration: 0.9), value: nav.seccion)
        }
        .foregroundStyle(paleta.tinta)
        .font(.texto())
        .tint(paleta.tinta)
        .sheet(item: $nav.hoja) { hoja in
            HojaVista(hoja: hoja)
                .environment(\.paleta, paleta)
                .environment(\.ahora, ahora)
                .environment(registro).environment(nav)
                .preferredColorScheme(paleta.oscura ? .dark : .light)
        }
        .environment(\.paleta, paleta)
        .environment(\.ahora, ahora)
        .environment(\.locale, Formato.locale)
        .environment(registro)
        .environment(nav)
        .preferredColorScheme(paleta.oscura ? .dark : .light)
        .onOpenURL(perform: abrir)
        .task(id: escena) { if escena == .active { await registro.activar() } }
        .task { await prepararDemo() }
    }

    private func abrir(_ url: URL) {
        switch url.host() {
        case "parar" where registro.estado.sesion != nil:
            nav.seccion = .hoy
            nav.hoja = .parar
        case "salud":
            nav.decir(registro.estado.pendientes.isEmpty ? "Guardado en Salud" : "Queda algo por guardar en Salud")
        case "salud-error":
            nav.decir("El atajo «Manta Salud» no ha terminado")
        default:
            nav.seccion = .hoy
        }
    }

    private func prepararDemo() async {
        #if DEBUG
        let entorno = ProcessInfo.processInfo.environment
        if let s = entorno["MANTA_SECCION"].flatMap(Seccion.init) { nav.seccion = s }
        if entorno["MANTA_DEMO"] == "vivo" { await registro.senalInicio() }
        switch entorno["MANTA_HOJA"] {
        case "atajos": nav.hoja = .atajos
        case "parar": nav.hoja = .parar
        case "noche": nav.hoja = registro.estado.noches.first.map { .noche($0.id) }
        case "corregir": nav.hoja = registro.estado.noches.first.map { .corregir($0.id) }
        default: break
        }
        #endif
    }
}

private struct Barra: View {
    @Binding var seccion: Seccion
    @Environment(\.paleta) private var c

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Seccion.allCases, id: \.self) { s in
                Button { seccion = s } label: {
                    VStack(spacing: 2) {
                        Image(systemName: icono(s)).font(.system(size: 19, weight: .semibold)).frame(height: 24)
                        Text(s.rawValue).font(.texto(13, .semi)).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .foregroundStyle(seccion == s ? c.tinta : c.suave)
                    .background(seccion == s ? c.barraActiva : .clear, in: .capsule)
                    .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(seccion == s ? .isSelected : [])
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .padding(5)
        .frame(height: 64)
        .background(c.barra, in: .capsule)
        .shadow(color: .black.opacity(0.2), radius: 9, y: 6)
        .padding(.horizontal, 16).padding(.bottom, 4)
    }

    private func icono(_ s: Seccion) -> String {
        switch s {
        case .hoy: "bed.double.fill"
        case .noches: "text.alignleft"
        case .automatico: "arrow.triangle.2.circlepath"
        }
    }
}

private struct Aparte: View {
    @Binding var mensaje: Mensaje?
    @Environment(Registro.self) private var registro

    var body: some View {
        if let m = mensaje {
            HStack {
                Text(m.texto).font(.texto(15, .semi))
                Spacer()
                if let antes = m.antes, let despues = m.despues {
                    Button("Deshacer") {
                        Task { await registro.restaurar(antes, siSigue: despues) }
                        mensaje = nil
                    }
                    .buttonStyle(Enlazado())
                }
            }
            .foregroundStyle(Color(hex: 0xffe9e2))
            .padding(.horizontal, 18).padding(.vertical, 4)
            .frame(minHeight: 52)
            .background(Color(hex: 0x35101d), in: .rect(cornerRadius: 24))
            .padding(.horizontal, 16)
            .task(id: m.id) {
                AccessibilityNotification.Announcement(m.texto).post()
                try? await Task.sleep(for: .seconds(6))
                if !Task.isCancelled { mensaje = nil }
            }
        }
    }
}
