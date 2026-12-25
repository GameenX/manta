import SwiftUI
import UIKit

struct Automatico: View {
    @Environment(\.paleta) private var c
    @Environment(\.ahora) private var ahora
    @Environment(Registro.self) private var registro
    @Environment(Navegacion.self) private var nav
    @Environment(\.scenePhase) private var escena
    @State private var sinMovimiento = false

    private var a: Ajustes { registro.estado.ajustes }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Titulo("Automático")
            Entradilla("Estas piezas hacen que no tengas que tocar nada.")
            VStack(spacing: 0) {
                let e = registro.estado
                Fila(titulo: "Al activarse Sueño", detalle: "Empieza el registro") {
                    Text(e.faltaInicio(ahora) ? "Sin señal" : senal(e.ultimaSenalInicio))
                }
                Fila(titulo: "Al desactivarse Sueño", detalle: "Termina y guarda en Salud", ultima: Caducidad.fecha == nil) {
                    Text(e.faltaFin(ahora) ? "Sin señal" : senal(e.ultimaSenalFin))
                }
                if let caduca = Caducidad.fecha {
                    let dias = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: ahora),
                                                              to: Calendar.current.startOfDay(for: caduca)).day ?? 0
                    Fila(titulo: "La app caduca el \(Formato.diaLargo(caduca))", detalle: "Vuelve a firmarla con Sideloadly", ultima: true) {
                        Text(dias <= 0 ? "Hoy" : dias == 1 ? "1 día" : "\(dias) días")
                    }
                }
            }
            .padding(.top, 12)
            Button("Configurar los atajos") { nav.hoja = .atajos }.buttonStyle(Boton()).padding(.top, 10)

            subtitulo("Si algo falla")
            ajuste("Avisar si no llega la señal", "20 min después de tu hora habitual", \.avisar)
            ajuste("Estimar con el movimiento",
                   sinMovimiento ? "iOS no permite leer el movimiento. Actívalo en Ajustes > Manta." : "Usa los últimos 7 días del iPhone", \.estimar)
            hora("Suelo acostarme", \.acostarse)
            hora("Suelo despertarme", \.levantarse, ultima: true)

            subtitulo("Durante la noche")
            ajuste("Live Activity", "Pausar y parar desde la pantalla bloqueada. A las 8 h iOS deja de actualizarla; el registro sigue.", \.liveActivity, ultima: true)
        }
        .onChange(of: escena, initial: true) { sinMovimiento = !Movimiento.permitido && !Movimiento.sinDecidir && !registro.esDemo }
    }

    private func senal(_ fecha: Date?) -> String { fecha.map { Formato.reciente($0, ahora) } ?? "Aún no" }

    private func subtitulo(_ t: String) -> some View {
        Text(t).font(.titular(20, .title3)).padding(.top, 28).padding(.bottom, 4).accessibilityAddTraits(.isHeader)
    }

    private func ajuste(_ t: String, _ d: String, _ clave: WritableKeyPath<Ajustes, Bool>, ultima: Bool = false) -> some View {
        Toggle(isOn: Binding(get: { a[keyPath: clave] }, set: { v in
            registro.cambiar { $0[keyPath: clave] = v }
            Task { await registro.sincronizar() }
        })) { Rotulo(titulo: t, detalle: d) }
            .toggleStyle(Interruptor()).modifier(Renglon(ultima: ultima))
    }

    private func hora(_ t: String, _ clave: WritableKeyPath<Ajustes, Int>, ultima: Bool = false) -> some View {
        HStack {
            Text(t).font(.texto(16, .fuerte))
            Spacer()
            SelectorHora(titulo: t, minutos: Binding(get: { a[keyPath: clave] }, set: { v in registro.cambiar { $0[keyPath: clave] = v } }))
        }
        .modifier(Renglon(ultima: ultima))
    }
}

/// Selector de hora del reloj, sin fecha.
struct SelectorHora: View {
    let titulo: String
    @Binding var minutos: Int

    var body: some View {
        DatePicker(titulo, selection: Binding(
            get: { Calendar.current.hora(minutos, dia: Calendar.current.startOfDay(for: Date())) },
            set: { minutos = Calendar.current.minutos($0) }
        ), displayedComponents: .hourAndMinute)
        .labelsHidden()
        .environment(\.locale, Formato.locale)
    }
}

/// Lanza el atajo «Manta Salud», el único que puede escribir en Salud sin una cuenta de pago.
@MainActor
enum Salud {
    static let atajo = "Manta Salud"

    static func guardar(_ nav: Navegacion) {
        var url = URLComponents(string: "shortcuts://x-callback-url/run-shortcut")!
        url.queryItems = [
            URLQueryItem(name: "name", value: atajo),
            URLQueryItem(name: "x-success", value: "manta://salud"),
            URLQueryItem(name: "x-cancel", value: "manta://salud-error"),
            URLQueryItem(name: "x-error", value: "manta://salud-error"),
        ]
        UIApplication.shared.open(url.url!) { abierto in
            if !abierto { nav.decir("No se ha podido abrir Atajos") }
        }
    }
}
