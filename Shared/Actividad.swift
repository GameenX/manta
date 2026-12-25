import ActivityKit
import AppIntents
import Foundation

struct AtributosNoche: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// Hora de inicio más lo descansado: un cronómetro desde aquí marca el tiempo contado.
        var base: Date
        var contado: TimeInterval
        var pausadaDesde: Date?
    }

    var inicio: Date
    /// iOS deja de actualizar la actividad a las ocho horas de pedirla.
    var pedida: Date
}

enum Enlace {
    static let parar = URL(string: "manta://parar")!
    static let abrir = URL(string: "manta://abrir")!
}

// Los botones de la Live Activity se compilan en la app y en el widget,
// pero iOS siempre los ejecuta en el proceso de la app.

struct PausarRegistro: LiveActivityIntent {
    static let title: LocalizedStringResource = "Pausar registro"
    static let description = IntentDescription("Deja de contar hasta que lo reanudes.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

    func perform() async throws -> some IntentResult {
        #if MANTA_APP
        await Registro.compartido.pausar()
        #endif
        return .result()
    }
}

struct ReanudarRegistro: LiveActivityIntent {
    static let title: LocalizedStringResource = "Reanudar registro"
    static let description = IntentDescription("Sigue contando la noche en pausa.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

    func perform() async throws -> some IntentResult {
        #if MANTA_APP
        await Registro.compartido.reanudar()
        #endif
        return .result()
    }
}
