import Foundation

enum Formato {
    static let locale = Locale(identifier: "es_ES")

    private static func formateador(_ formato: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = locale
        f.dateFormat = formato
        return f
    }

    private static let reloj = formateador("HH:mm")
    private static let corto = formateador("EEE d")
    private static let largo = formateador("EEEE d")
    private static let semana = formateador("EEEE")

    static func hora(_ fecha: Date) -> String { reloj.string(from: fecha) }
    static func hora(minutos: Int) -> String { String(format: "%02d:%02d", minutos / 60 % 24, minutos % 60) }
    static func diaCorto(_ fecha: Date) -> String { corto.string(from: fecha) }
    static func diaLargo(_ fecha: Date) -> String { largo.string(from: fecha) }
    static func noche(_ clave: Date) -> String { "Noche del \(largo.string(from: clave))" }

    static func partes(_ t: TimeInterval) -> (h: Int, min: Int) {
        let minutos = Int(t / 60)
        return (minutos / 60, minutos % 60)
    }

    static func duracion(_ t: TimeInterval) -> String {
        let p = partes(t)
        return "\(p.h) h \(p.min) min"
    }

    static func corta(_ t: TimeInterval) -> String {
        let p = partes(t)
        return String(format: "%d:%02d", p.h, p.min)
    }

    /// «Hoy 23:40», «Ayer 07:30», «lunes 23:41».
    static func reciente(_ fecha: Date, _ ahora: Date, _ cal: Calendar = .current) -> String {
        let dias = cal.dateComponents([.day], from: cal.startOfDay(for: fecha), to: cal.startOfDay(for: ahora)).day ?? 0
        let dia = switch dias {
        case 0: "Hoy"
        case 1: "Ayer"
        case 2...6: semana.string(from: fecha).capitalized(with: locale)
        default: corto.string(from: fecha)
        }
        return "\(dia) \(hora(fecha))"
    }
}
