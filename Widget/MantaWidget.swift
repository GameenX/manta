import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct MantaWidgets: WidgetBundle {
    var body: some Widget { NocheEnVivo() }
}

private let fondo = Color(hex: 0x2b090d)
private let tinta = Color(hex: 0xffa08b)

struct NocheEnVivo: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AtributosNoche.self) { contexto in
            Tarjeta(contexto: contexto)
                .padding(.horizontal, 18).padding(.vertical, 16)
                .activityBackgroundTint(fondo)
                .activitySystemActionForegroundColor(tinta)
                .widgetURL(Enlace.abrir)
        } dynamicIsland: { contexto in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(contexto.state.pausadaDesde == nil ? "En cama" : "En pausa").font(.texto(14, .fuerte)).padding(.leading, 6)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text("Desde las \(Formato.hora(contexto.attributes.inicio))").font(.texto(14)).padding(.trailing, 6)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if contexto.isStale {
                        Text("El registro sigue.").font(.texto(15))
                    } else {
                        VStack(alignment: .leading, spacing: 10) {
                            Cronometro(estado: contexto.state).font(.titular(28, .title))
                            Mandos(enPausa: contexto.state.pausadaDesde != nil)
                        }
                    }
                }
            } compactLeading: {
                Image(systemName: contexto.state.pausadaDesde == nil ? "bed.double.fill" : "pause.fill").foregroundStyle(tinta)
            } compactTrailing: {
                Cronometro(estado: contexto.state).font(.texto(14, .fuerte)).multilineTextAlignment(.trailing).frame(maxWidth: 62)
            } minimal: {
                Image(systemName: "bed.double.fill").foregroundStyle(tinta)
            }
            .keylineTint(tinta)
            .widgetURL(Enlace.abrir)
        }
    }
}

private struct Tarjeta: View {
    let contexto: ActivityViewContext<AtributosNoche>

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                if let desde = contexto.state.pausadaDesde {
                    Text("En pausa desde las \(Formato.hora(desde))")
                } else {
                    Text("En cama desde las \(Formato.hora(contexto.attributes.inicio))")
                }
                Spacer()
                Text("Manta").font(.texto(15, .fuerte))
            }
            .font(.texto(15))
            if contexto.isStale {
                Text("El registro sigue. iOS ya no actualiza esta tarjeta porque han pasado 8 horas.")
                    .font(.texto(15)).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
            } else {
                Cronometro(estado: contexto.state).font(.titular(34)).padding(.top, 2)
                Mandos(enPausa: contexto.state.pausadaDesde != nil).padding(.top, 12)
            }
        }
        .foregroundStyle(tinta)
    }
}

/// iOS hace avanzar el cronómetro: la app no se despierta para actualizarlo.
private struct Cronometro: View {
    let estado: AtributosNoche.ContentState

    var body: some View {
        Group {
            if estado.pausadaDesde != nil {
                Text(Formato.duracion(estado.contado))
            } else {
                Text(timerInterval: estado.base...estado.base.addingTimeInterval(16 * 3600), countsDown: false)
            }
        }
        .monospacedDigit().lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(tinta)
    }
}

private struct Mandos: View {
    let enPausa: Bool

    var body: some View {
        HStack(spacing: 10) {
            if enPausa {
                Button(intent: ReanudarRegistro()) { etiqueta("Reanudar") }
            } else {
                Button(intent: PausarRegistro()) { etiqueta("Pausar") }
            }
            // Parar abre la app y pide confirmación: un roce medio dormido no debe cortar la noche.
            Link(destination: Enlace.parar) { etiqueta("Parar") }
        }
        .buttonStyle(.plain)
    }

    private func etiqueta(_ texto: String) -> some View {
        Text(texto).font(.texto(16, .fuerte)).foregroundStyle(Color(hex: 0xffb3a1))
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(Color(hex: 0x5a1a1c), in: .capsule)
    }
}
