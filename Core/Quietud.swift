import Foundation

/// Lo que dice el coprocesador de movimiento a partir de un instante.
struct Actividad: Equatable {
    enum Tipo { case quieto, manipulado, desplazamiento }
    let inicio: Date
    let tipo: Tipo
    /// Falso si iOS da poca confianza a la clasificación.
    var segura = true
}

enum Quietud {
    /// Coger el móvil un momento para ver la hora no parte la noche; andar, sí.
    static let huecoMaximo: TimeInterval = 5 * 60
    static let bloqueMinimo: TimeInterval = 3 * 3600

    /// El rato más largo con el iPhone quieto. Sirve para estimar un inicio o un final perdidos.
    static func bloque(_ actividades: [Actividad], desde: Date, hasta: Date) -> DateInterval? {
        let orden = actividades.filter { $0.inicio < hasta }.sorted { $0.inicio < $1.inicio }
        var bloques: [DateInterval] = []
        var anduvo = false
        for (i, actividad) in orden.enumerated() {
            let inicio = max(actividad.inicio, desde)
            let fin = i + 1 < orden.count ? orden[i + 1].inicio : hasta
            guard fin > inicio else { continue }
            switch actividad.tipo {
            case .desplazamiento: anduvo = true
            case .manipulado: break
            case .quieto:
                if let ultimo = bloques.last, !anduvo, inicio.timeIntervalSince(ultimo.end) <= huecoMaximo {
                    bloques[bloques.count - 1] = DateInterval(start: ultimo.start, end: fin)
                } else {
                    bloques.append(DateInterval(start: inicio, end: fin))
                }
                anduvo = false
            }
        }
        return bloques.filter { $0.duration >= bloqueMinimo }.max { $0.duration < $1.duration }
    }

    /// Andar con el iPhone, aunque sea hasta el baño.
    static let paseoMinimo: TimeInterval = 30
    /// Tenerlo en la mano un buen rato, no solo mirar la hora.
    static let usoMinimo: TimeInterval = 5 * 60
    /// Más de esto sin cambios no es uso: el sensor se quedó sin saber qué pasa.
    static let usoCreible: TimeInterval = 30 * 60

    /// Los ratos en que es claro que había alguien despierto. Un golpe o un gesto suelto no cuentan.
    static func despiertos(_ actividades: [Actividad], desde: Date, hasta: Date) -> [DateInterval] {
        struct Rato { var inicio: Date; var fin: Date; var paseo = 0.0; var uso = 0.0 }
        let orden = actividades.filter { $0.inicio < hasta }.sorted { $0.inicio < $1.inicio }
        var ratos: [Rato] = []
        for (i, actividad) in orden.enumerated() where actividad.tipo != .quieto {
            let inicio = max(actividad.inicio, desde)
            let fin = i + 1 < orden.count ? orden[i + 1].inicio : hasta
            let duracion = fin.timeIntervalSince(inicio)
            guard duracion > 0, actividad.tipo == .desplazamiento || duracion <= usoCreible else { continue }
            if ratos.isEmpty || inicio.timeIntervalSince(ratos[ratos.count - 1].fin) > 120 {
                ratos.append(Rato(inicio: inicio, fin: fin))
            }
            ratos[ratos.count - 1].fin = fin
            if actividad.tipo == .desplazamiento, actividad.segura {
                ratos[ratos.count - 1].paseo += duracion
            }
            ratos[ratos.count - 1].uso += duracion
        }
        return ratos
            .filter { $0.paseo >= paseoMinimo || $0.uso >= usoMinimo }
            .map { DateInterval(start: $0.inicio, end: $0.fin) }
    }

    /// Los instantes en que el iPhone se movió, sin repetir los que van seguidos.
    static func movimientos(_ actividades: [Actividad], desde: Date, hasta: Date) -> [Date] {
        var marcas: [Date] = []
        for actividad in actividades.sorted(by: { $0.inicio < $1.inicio })
        where actividad.tipo != .quieto && actividad.inicio > desde && actividad.inicio < hasta {
            if let ultima = marcas.last, actividad.inicio.timeIntervalSince(ultima) < 5 * 60 { continue }
            marcas.append(actividad.inicio)
        }
        return marcas
    }
}
