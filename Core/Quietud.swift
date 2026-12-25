import Foundation

/// Lo que dice el coprocesador de movimiento a partir de un instante.
struct Actividad: Equatable {
    enum Tipo { case quieto, manipulado, desplazamiento }
    let inicio: Date
    let tipo: Tipo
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
