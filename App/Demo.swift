#if DEBUG
import Foundation

/// Estados de ejemplo para las capturas de las pruebas. No se compilan en la versión que se instala.
enum Demo {
    /// Minutos desde las 00:00 del día en que te acuestas, en diciembre de 2026.
    private static func fecha(_ dia: Int, _ minutos: Int) -> Date {
        let base = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: dia))!
        return Calendar.current.date(byAdding: .minute, value: minutos, to: base)!
    }

    private static func noche(_ d: Int, _ s: Int, _ e: Int, _ m: [Int], _ p: [(Int, Int)] = []) -> Noche {
        var n = Noche(inicio: fecha(d, s), fin: fecha(d, e),
                      pausas: p.map { Pausa(inicio: fecha(d, $0.0), fin: fecha(d, $0.1)) },
                      movimientos: m.map { fecha(d, $0) })
        n.guardados = Set(n.tramos.map(\.id))
        return n
    }

    static func preparar(_ nombre: String) -> (Estado, Date)? {
        var e = Estado()
        guard nombre != "nueva" else { return (e, fecha(25, 1410)) }
        e.ultimaSenalInicio = fecha(24, 1495)
        e.ultimaSenalFin = fecha(24, 1978)
        e.noches = [
            noche(24, 1495, 1978, [1509, 1640, 1801, 1974]), noche(23, 1418, 1886, [1431, 1702, 1883]),
            noche(22, 1424, 1890, [1440, 1555, 1888]), noche(21, 1409, 1889, [1420, 1799, 1886], [(1622, 1641)]),
            noche(20, 1432, 1891, [1452, 1690, 1889]), noche(18, 1476, 1967, [1490, 1600, 1850, 1962]),
        ]
        var sesion = Sesion(inicio: fecha(25, 1420))
        switch nombre {
        case "espera": return (e, fecha(25, 1410))
        case "sinInicio": return (e, fecha(25, 1445))
        case "durmiendo":
            e.sesion = sesion
            return (e, fecha(25, 1420 + 252))
        case "pausa":
            sesion.pausas = [Pausa(inicio: fecha(25, 1420 + 252))]
            e.sesion = sesion
            return (e, fecha(25, 1420 + 260))
        case "sinFin":
            e.sesion = sesion
            return (e, fecha(25, 1925))
        case "hecha":
            var hoy = noche(25, 1420, 1890, [1432, 1561, 1726, 1887], [(1640, 1655)])
            hoy.guardados = []
            hoy.despiertos = [DateInterval(start: fecha(25, 1561), end: fecha(25, 1572))]
            e.noches.insert(hoy, at: 0)
            e.ultimaSenalInicio = hoy.inicio
            e.ultimaSenalFin = hoy.fin
            return (e, fecha(25, 1900))
        default: return nil
        }
    }
}
#endif
