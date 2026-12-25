import ActivityKit
import Foundation

/// Mantiene la Live Activity igual que el estado. Si iOS no la permite, el registro sigue sin ella.
@MainActor
enum EnVivo {
    static let vida: TimeInterval = 8 * 3600

    static func sincronizar(_ estado: Estado) async {
        let actuales = Activity<AtributosNoche>.activities
        guard let sesion = estado.sesion, estado.ajustes.liveActivity else {
            for actividad in actuales { await actividad.end(nil, dismissalPolicy: .immediate) }
            return
        }
        let ahora = Date()
        let contado = sesion.contado(hasta: ahora)
        let contenido = AtributosNoche.ContentState(
            base: ahora.addingTimeInterval(-contado), contado: contado, pausadaDesde: sesion.pausadaDesde)

        var vigente = false
        for actividad in actuales {
            if !vigente, abs(actividad.attributes.inicio.timeIntervalSince(sesion.inicio)) < 1 {
                vigente = true
                await actividad.update(ActivityContent(state: contenido, staleDate: caduca(actividad.attributes.pedida)))
            } else {
                await actividad.end(nil, dismissalPolicy: .immediate)
            }
        }
        // Pasadas ocho horas no se pide otra: la noche está a punto de acabar.
        guard !vigente, ahora.timeIntervalSince(sesion.inicio) < vida,
              ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        _ = try? Activity.request(
            attributes: AtributosNoche(inicio: sesion.inicio, pedida: ahora),
            content: ActivityContent(state: contenido, staleDate: caduca(ahora)))
    }

    /// Un poco antes del límite, para que la tarjeta llegue a decir que el registro sigue.
    private static func caduca(_ pedida: Date) -> Date { pedida.addingTimeInterval(vida - 120) }
}
