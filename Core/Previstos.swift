import Foundation

struct Aviso: Equatable {
    let id: String
    let fecha: Date
    let titulo: String
    let texto: String
}

extension Estado {
    /// Los avisos que deben quedar programados. Se recalculan enteros en cada cambio.
    func avisos(_ ahora: Date, caduca: Date?, _ cal: Calendar = .current) -> [Aviso] {
        guard ajustes.avisar else { return [] }
        var lista: [Aviso] = []
        if ultimaSenalInicio != nil {
            var hora = cal.anterior(ajustes.acostarse, hasta: ahora)
            for _ in 0...7 {
                let aviso = hora.addingTimeInterval(20 * 60)
                let ocupada = sesion.map { aviso.timeIntervalSince($0.inicio) < Self.abandono } ?? false
                let bloqueada = sinEmpezarHasta.map { aviso < $0 } ?? false
                let hecha = noches.contains { $0.fin > hora.addingTimeInterval(-4 * 3600) }
                if aviso > ahora, !ocupada, !bloqueada, !hecha {
                    lista.append(Aviso(id: "inicio-\(lista.count)", fecha: aviso, titulo: "El registro no ha empezado",
                                       texto: ajustes.estimar ? "Si no haces nada, calcularé el inicio por la mañana."
                                                              : "Abre Manta y toca «Me voy a dormir»."))
                }
                hora = cal.proxima(ajustes.acostarse, despuesDe: hora)
            }
        }
        if let limite = limiteFin(cal), limite > ahora {
            lista.append(Aviso(id: "fin", fecha: limite, titulo: "El registro sigue contando",
                               texto: "Si ya te has levantado, abre Manta y toca «Desperté»."))
        }
        if let caduca {
            let vispera = caduca.addingTimeInterval(-24 * 3600)
            if vispera > ahora {
                lista.append(Aviso(id: "caduca", fecha: vispera, titulo: "Manta caduca mañana",
                                   texto: "Vuelve a firmarla con Sideloadly o el registro automático dejará de funcionar."))
            }
        }
        return lista
    }
}

enum Caducidad {
    /// La fecha está en el perfil de firma, un plist envuelto en datos binarios.
    static func leer(_ datos: Data) -> Date? {
        guard let a = datos.range(of: Data("<?xml".utf8)),
              let b = datos.range(of: Data("</plist>".utf8), in: a.lowerBound..<datos.endIndex),
              let plist = try? PropertyListSerialization.propertyList(from: datos[a.lowerBound..<b.upperBound], format: nil) as? [String: Any]
        else { return nil }
        return plist["ExpirationDate"] as? Date
    }

    static let fecha: Date? = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision")
        .flatMap { try? Data(contentsOf: $0) }
        .flatMap(leer)
}
