import Foundation

struct Pausa: Codable, Equatable {
    var inicio: Date
    var fin: Date?
}

enum Origen: String, Codable {
    case automatico, estimado, manual
}

/// Un intervalo continuo, en cama o despierto: lo que se guarda en Salud como una muestra.
struct Tramo: Equatable, Identifiable {
    let id: String
    let inicio: Date
    let fin: Date
}

struct Noche: Codable, Equatable, Identifiable {
    var id = UUID()
    var inicio: Date
    var fin: Date
    var pausas: [Pausa] = []
    var movimientos: [Date] = []
    /// Ratos con movimiento claro. `nil` si aún no se han calculado: las noches
    /// guardadas por versiones anteriores no traen este dato.
    var despiertos: [DateInterval]?
    var origen: Origen = .automatico
    var finEstimado = false
    /// Cambia al corregir las horas, para no confundir muestras viejas con nuevas.
    var version = 0
    var guardados: Set<String> = []

    static let minima: TimeInterval = 10 * 60
    static let maxima: TimeInterval = 16 * 3600

    /// La noche sin las pausas. Los restos de menos de un minuto no cuentan.
    var tramos: [Tramo] {
        var cortes: [(Date, Date)] = []
        var desde = inicio
        for pausa in pausas.sorted(by: { $0.inicio < $1.inicio }) {
            cortes.append((desde, min(pausa.inicio, fin)))
            desde = max(desde, pausa.fin ?? fin)
        }
        cortes.append((desde, fin))
        return cortes
            .filter { $0.1.timeIntervalSince($0.0) >= 60 }
            .enumerated()
            .map { Tramo(id: "\(id.uuidString)#\(version)#\($0.offset)", inicio: $0.element.0, fin: $0.element.1) }
    }

    var duracion: TimeInterval { tramos.reduce(0) { $0 + $1.fin.timeIntervalSince($1.inicio) } }
    var pendientes: [Tramo] { tramos.filter { !guardados.contains($0.id) } }
    var enSalud: Bool { pendientes.isEmpty }

    /// Los ratos despierto, sin lo que cae en una pausa. No restan tiempo en cama.
    var despertares: [Tramo] {
        (despiertos ?? [])
            .flatMap { rato in tramos.compactMap { DateInterval(start: $0.inicio, end: $0.fin).intersection(with: rato) } }
            .filter { $0.duration >= 30 }
            .enumerated()
            .map { Tramo(id: "\(id.uuidString)#\(version)#d\($0.offset)", inicio: $0.element.start, fin: $0.element.end) }
    }

    /// Van aparte de `enSalud`: quien no use esa parte del atajo no debe ver la noche sin guardar.
    var despertaresPendientes: [Tramo] { despertares.filter { !guardados.contains($0.id) } }

    mutating func corregir(inicio nuevoInicio: Date, fin nuevoFin: Date) {
        guard nuevoInicio != inicio || nuevoFin != fin else { return }
        inicio = nuevoInicio
        fin = nuevoFin
        pausas = pausas.filter { $0.inicio > nuevoInicio && ($0.fin ?? nuevoFin) < nuevoFin }
        movimientos = movimientos.filter { $0 > nuevoInicio && $0 < nuevoFin }
        despiertos = despiertos?.compactMap { $0.intersection(with: DateInterval(start: nuevoInicio, end: nuevoFin)) }
        origen = .manual
        finEstimado = false
        version += 1
        guardados = []
    }
}

/// El registro en curso.
struct Sesion: Codable, Equatable {
    var inicio: Date
    var pausas: [Pausa] = []
    var origen: Origen = .automatico

    var pausadaDesde: Date? {
        guard let ultima = pausas.last, ultima.fin == nil else { return nil }
        return ultima.inicio
    }

    func contado(hasta ahora: Date) -> TimeInterval {
        let final = pausadaDesde ?? ahora
        let descanso = pausas.reduce(0.0) { suma, pausa in
            guard let fin = pausa.fin else { return suma }
            return suma + fin.timeIntervalSince(pausa.inicio)
        }
        return max(0, final.timeIntervalSince(inicio) - descanso)
    }
}

struct Ajustes: Codable, Equatable {
    /// Minutos desde las 00:00.
    var acostarse = 23 * 60 + 40
    var levantarse = 7 * 60 + 30
    var avisar = true
    var estimar = true
    var liveActivity = true
}

struct Estado: Codable, Equatable {
    var sesion: Sesion?
    var noches: [Noche] = []
    var ajustes = Ajustes()
    var ultimaSenalInicio: Date?
    var ultimaSenalFin: Date?
    /// Tras parar o descartar a mano, Sueño no reinicia el registro hasta la próxima noche.
    var sinEmpezarHasta: Date?
}

// MARK: - Reglas

extension Estado {
    /// Una sesión más larga que esto es de otra noche: no llegó la señal de fin.
    static let abandono: TimeInterval = 12 * 3600

    func sesionAbandonada(_ ahora: Date) -> Bool {
        guard let sesion else { return false }
        return ahora.timeIntervalSince(sesion.inicio) >= Self.abandono
    }

    func puedeEmpezar(_ ahora: Date) -> Bool {
        sesion == nil && (sinEmpezarHasta.map { ahora >= $0 } ?? true)
    }

    mutating func empezar(_ ahora: Date, origen: Origen) {
        guard sesion == nil else { return }
        sesion = Sesion(inicio: ahora, origen: origen)
        sinEmpezarHasta = nil
    }

    mutating func pausar(_ ahora: Date) {
        guard sesion != nil, sesion?.pausadaDesde == nil else { return }
        sesion?.pausas.append(Pausa(inicio: ahora))
    }

    mutating func reanudar(_ ahora: Date) {
        guard let desde = sesion?.pausadaDesde, let ultima = sesion?.pausas.indices.last else { return }
        if ahora.timeIntervalSince(desde) < 1 {
            sesion?.pausas.removeLast()
        } else {
            sesion?.pausas[ultima].fin = ahora
        }
    }

    /// Cierra la sesión. Si estaba en pausa, la noche acaba donde empezó la pausa.
    /// Devuelve `nil` si duró menos de diez minutos: no es una noche.
    @discardableResult
    mutating func terminar(_ ahora: Date, estimado: Bool = false) -> Noche? {
        guard var cerrada = sesion else { return nil }
        sesion = nil
        var fin = ahora
        if let pausa = cerrada.pausadaDesde {
            fin = min(pausa, ahora)
            cerrada.pausas.removeLast()
        }
        let pausas = cerrada.pausas.filter { ($0.fin ?? fin) <= fin }
        let noche = Noche(inicio: cerrada.inicio, fin: fin, pausas: pausas, origen: cerrada.origen, finEstimado: estimado)
        guard noche.duracion >= Noche.minima else { return nil }
        noches.append(noche)
        return noche
    }

    /// Al llegar un final sin inicio, ¿hay que calcular la noche?
    func debeEstimarInicio(_ ahora: Date) -> Bool {
        guard sesion == nil, sinEmpezarHasta == nil, ajustes.estimar else { return false }
        return !noches.contains { ahora.timeIntervalSince($0.fin) < 12 * 3600 }
    }

    mutating func confirmar(tramo id: String) {
        guard let i = noches.firstIndex(where: { ($0.tramos + $0.despertares).contains { $0.id == id } }) else { return }
        noches[i].guardados.insert(id)
    }

    var pendientes: [Tramo] {
        noches.flatMap(\.pendientes).sorted { $0.inicio < $1.inicio }
    }

    var despertaresPendientes: [Tramo] {
        noches.flatMap(\.despertaresPendientes).sorted { $0.inicio < $1.inicio }
    }
}

// MARK: - Calendario de las noches

extension Calendar {
    /// El día en que te acuestas. Las 02:00 del sábado son la noche del viernes.
    func claveNoche(_ fecha: Date) -> Date {
        let dia = startOfDay(for: fecha)
        return component(.hour, from: fecha) < 12 ? date(byAdding: .day, value: -1, to: dia)! : dia
    }

    func hora(_ minutos: Int, dia: Date) -> Date {
        date(bySettingHour: minutos / 60, minute: minutos % 60, second: 0, of: dia) ?? dia
    }

    /// Una hora del reloj dentro de la noche que empieza ese día.
    func enNoche(_ clave: Date, minutos: Int) -> Date {
        hora(minutos, dia: minutos < 720 ? date(byAdding: .day, value: 1, to: clave)! : clave)
    }

    /// La próxima vez que el reloj marque esos minutos, estrictamente después de `fecha`.
    func proxima(_ minutos: Int, despuesDe fecha: Date) -> Date {
        let hoy = hora(minutos, dia: startOfDay(for: fecha))
        return hoy > fecha ? hoy : hora(minutos, dia: date(byAdding: .day, value: 1, to: startOfDay(for: fecha))!)
    }

    func anterior(_ minutos: Int, hasta fecha: Date) -> Date {
        let hoy = hora(minutos, dia: startOfDay(for: fecha))
        return hoy <= fecha ? hoy : hora(minutos, dia: date(byAdding: .day, value: -1, to: startOfDay(for: fecha))!)
    }

    func minutos(_ fecha: Date) -> Int {
        component(.hour, from: fecha) * 60 + component(.minute, from: fecha)
    }

    /// Convierte dos horas del reloj en una noche válida, o `nil` si no lo es.
    func intervalo(clave: Date, acoste: Int, levante: Int, ahora: Date) -> DateInterval? {
        let inicio = enNoche(clave, minutos: acoste)
        let fin = proxima(levante, despuesDe: inicio)
        let duracion = fin.timeIntervalSince(inicio)
        guard duracion >= Noche.minima, duracion <= Noche.maxima, fin <= ahora else { return nil }
        return DateInterval(start: inicio, end: fin)
    }
}

// MARK: - Qué se muestra

enum Fase { case espera, durmiendo, pausa, hecha }

extension Estado {
    private static let antes: TimeInterval = 4 * 3600

    /// La noche recién terminada se muestra hasta cuatro horas antes de volver a acostarse.
    func nocheReciente(_ ahora: Date, _ cal: Calendar = .current) -> Noche? {
        let minutos = (ajustes.acostarse - 240 + 1440) % 1440
        let corte = cal.anterior(minutos, hasta: ahora)
        return noches.filter { $0.fin > corte }.max { $0.fin < $1.fin }
    }

    func fase(_ ahora: Date, _ cal: Calendar = .current) -> Fase {
        if let sesion { return sesion.pausadaDesde == nil ? .durmiendo : .pausa }
        return nocheReciente(ahora, cal) == nil ? .espera : .hecha
    }

    var configurada: Bool { ultimaSenalInicio != nil || ultimaSenalFin != nil }

    /// Pasaron veinte minutos de la hora habitual y Sueño no ha dicho nada.
    func faltaInicio(_ ahora: Date, _ cal: Calendar = .current) -> Bool {
        guard configurada, puedeEmpezar(ahora) else { return false }
        let hora = cal.anterior(ajustes.acostarse, hasta: ahora)
        let pasado = ahora.timeIntervalSince(hora)
        guard pasado >= 20 * 60, pasado < 8 * 3600 else { return false }
        return !noches.contains { $0.fin > hora.addingTimeInterval(-Self.antes) }
    }

    func limiteFin(_ cal: Calendar = .current) -> Date? {
        guard let sesion else { return nil }
        return cal.proxima(ajustes.levantarse, despuesDe: sesion.inicio.addingTimeInterval(3600)).addingTimeInterval(30 * 60)
    }

    func faltaFin(_ ahora: Date, _ cal: Calendar = .current) -> Bool {
        limiteFin(cal).map { ahora >= $0 } ?? false
    }
}

struct FilaNoche: Identifiable, Equatable {
    let clave: Date
    let noche: Noche?
    var id: String { noche?.id.uuidString ?? "\(clave.timeIntervalSince1970)" }
}

extension Estado {
    /// Las últimas `cuantas` noches, con huecos para las que no tienen registro.
    func filas(_ cuantas: Int, _ ahora: Date, _ cal: Calendar = .current) -> [FilaNoche] {
        guard let primera = noches.map({ cal.claveNoche($0.inicio) }).min() else { return [] }
        let porClave = Dictionary(grouping: noches) { cal.claveNoche($0.inicio) }
        var clave = cal.claveNoche(ahora)
        // La noche de hoy no es un hueco mientras no haya pasado la hora de levantarse.
        if porClave[clave] == nil, sesion != nil || ahora < cal.proxima(ajustes.levantarse, despuesDe: cal.enNoche(clave, minutos: ajustes.acostarse)) {
            clave = cal.date(byAdding: .day, value: -1, to: clave)!
        }
        var filas: [FilaNoche] = []
        for _ in 0..<cuantas where clave >= primera {
            let suyas = (porClave[clave] ?? []).sorted { $0.inicio > $1.inicio }
            filas += suyas.isEmpty ? [FilaNoche(clave: clave, noche: nil)] : suyas.map { FilaNoche(clave: clave, noche: $0) }
            clave = cal.date(byAdding: .day, value: -1, to: clave)!
        }
        return filas
    }
}

func media(_ filas: [FilaNoche]) -> (duracion: TimeInterval, noches: Int) {
    let conDatos = filas.filter { $0.noche != nil }
    let noches = Set(conDatos.map(\.clave)).count
    guard noches > 0 else { return (0, 0) }
    return (conDatos.reduce(0) { $0 + $1.noche!.duracion } / Double(noches), noches)
}
