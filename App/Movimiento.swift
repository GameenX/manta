import CoreMotion

/// Historial de movimiento que iOS guarda durante siete días, sin tener que grabar nada de noche.
@MainActor
enum Movimiento {
    static var disponible: Bool { CMMotionActivityManager.isActivityAvailable() }
    static var sinDecidir: Bool { disponible && CMMotionActivityManager.authorizationStatus() == .notDetermined }
    static var permitido: Bool { disponible && CMMotionActivityManager.authorizationStatus() == .authorized }

    static func pedirPermiso() async {
        guard sinDecidir else { return }
        _ = await consultar(desde: Date(timeIntervalSinceNow: -60), hasta: Date(), limite: 60)
    }

    static func actividades(desde: Date, hasta: Date) async -> [Actividad] {
        guard permitido, desde < hasta else { return [] }
        return await consultar(desde: desde, hasta: hasta, limite: 6)
    }

    /// Con límite de tiempo: un atajo que tarda demasiado se cancela y perdería el guardado en Salud.
    private static func consultar(desde: Date, hasta: Date, limite: Double) async -> [Actividad] {
        let gestor = CMMotionActivityManager()
        return await withCheckedContinuation { continuacion in
            var pendiente: CheckedContinuation<[Actividad], Never>? = continuacion
            gestor.queryActivityStarting(from: desde, to: hasta, to: .main) { lista, _ in
                pendiente?.resume(returning: (lista ?? []).map { Actividad(inicio: $0.startDate, tipo: tipo($0), segura: $0.confidence != .low) })
                pendiente = nil
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + limite) {
                _ = gestor
                pendiente?.resume(returning: [])
                pendiente = nil
            }
        }
    }

    nonisolated private static func tipo(_ a: CMMotionActivity) -> Actividad.Tipo {
        if a.walking || a.running || a.cycling || a.automotive { return .desplazamiento }
        return a.stationary ? .quieto : .manipulado
    }
}
