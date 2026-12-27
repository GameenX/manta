import AppIntents
import Foundation

// Lo que usan las automatizaciones de Atajos. Ninguna acción abre la app ni pregunta nada,
// y todas funcionan con el iPhone bloqueado.

struct EmpezarRegistro: LiveActivityIntent {
    static let title: LocalizedStringResource = "Empezar registro"
    static let description = IntentDescription("Ponla en la automatización que se ejecuta al activarse Sueño.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

    func perform() async throws -> some IntentResult {
        await Registro.compartido.senalInicio()
        return .result()
    }
}

struct TerminarRegistro: LiveActivityIntent {
    static let title: LocalizedStringResource = "Terminar registro"
    static let description = IntentDescription("Ponla en la automatización que se ejecuta al desactivarse Sueño.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

    func perform() async throws -> some IntentResult {
        await Registro.compartido.senalFin()
        return .result()
    }
}

struct TramosParaSalud: AppIntent {
    static let title: LocalizedStringResource = "Tramos para Salud"
    static let description = IntentDescription("Devuelve lo que falta por guardar en Salud, con su inicio y su fin.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

    func perform() async throws -> some IntentResult & ReturnsValue<[TramoEnCama]> {
        .result(value: await Registro.compartido.tramosPendientes().map(TramoEnCama.init))
    }
}

struct DespertaresParaSalud: AppIntent {
    static let title: LocalizedStringResource = "Despertares para Salud"
    static let description = IntentDescription("Devuelve los ratos despierto que faltan por guardar en Salud, con su inicio y su fin.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

    func perform() async throws -> some IntentResult & ReturnsValue<[TramoEnCama]> {
        .result(value: await Registro.compartido.despertaresPendientes().map(TramoEnCama.init))
    }
}

struct ConfirmarGuardado: AppIntent {
    static let title: LocalizedStringResource = "Confirmar guardado en Salud"
    static let description = IntentDescription("Marca un tramo como guardado para no repetirlo.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

    @Parameter(title: "Tramo")
    var tramo: TramoEnCama

    static var parameterSummary: some ParameterSummary { Summary("Confirmar \(\.$tramo) en Salud") }

    func perform() async throws -> some IntentResult {
        await Registro.compartido.confirmar(tramo: tramo.id)
        return .result()
    }
}

/// También representa los ratos despierto. El nombre no cambia porque los atajos ya creados lo usan.
struct TramoEnCama: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Tramo"
    static let defaultQuery = BuscarTramos()

    let id: String

    @Property(title: "Inicio")
    var inicio: Date

    @Property(title: "Fin")
    var fin: Date

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(Formato.diaCorto(inicio)), \(Formato.hora(inicio)) a \(Formato.hora(fin))")
    }

    init(_ tramo: Tramo) {
        id = tramo.id
        inicio = tramo.inicio
        fin = tramo.fin
    }
}

struct BuscarTramos: EntityQuery {
    func entities(for ids: [String]) async throws -> [TramoEnCama] {
        await Registro.compartido.tramos(ids).map(TramoEnCama.init)
    }

    func suggestedEntities() async throws -> [TramoEnCama] {
        await Registro.compartido.tramosPendientes().map(TramoEnCama.init)
    }
}
