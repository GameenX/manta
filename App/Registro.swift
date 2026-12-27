import Foundation
import Observation

/// Único dueño del estado. Lo usan las pantallas y los atajos, siempre dentro del proceso de la app.
@MainActor
@Observable
final class Registro {
    static let compartido = Registro()

    private(set) var estado = Estado()
    /// Hora calculada a la que te levantaste, cuando no llega el final.
    private(set) var levanteEstimado: Date?

    @ObservationIgnored private let archivo: URL?
    @ObservationIgnored private var legible = true
    /// Solo en las demos de las pruebas: diferencia con el reloj real.
    @ObservationIgnored private var desfase: TimeInterval = 0

    private init() {
        #if DEBUG
        if let demo = ProcessInfo.processInfo.environment["MANTA_DEMO"], let (e, reloj) = Demo.preparar(demo) {
            archivo = nil
            estado = e
            desfase = reloj.timeIntervalSinceNow
            return
        }
        #endif
        let carpeta = URL.applicationSupportDirectory
        try? FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
        archivo = carpeta.appending(path: "manta.json")
        cargar()
    }

    init(archivo: URL?) {
        self.archivo = archivo
        cargar()
    }

    func ahora(_ real: Date = Date()) -> Date { real.addingTimeInterval(desfase) }
    var esDemo: Bool { archivo == nil }

    // MARK: Señales de Sueño

    func senalInicio() async {
        let ahora = ahora()
        await cerrarAbandonada(ahora)
        mutar { e in
            e.ultimaSenalInicio = ahora
            if e.puedeEmpezar(ahora) { e.empezar(ahora, origen: .automatico) }
        }
        await sincronizar()
    }

    func senalFin() async {
        let ahora = ahora()
        var nueva: Noche?
        if estado.sesionAbandonada(ahora), ahora.timeIntervalSince(estado.sesion!.inicio) > Noche.maxima {
            nueva = await cerrarAbandonada(ahora)
            mutar { $0.ultimaSenalFin = ahora }
        } else if estado.sesion != nil {
            mutar { e in
                e.ultimaSenalFin = ahora
                nueva = e.terminar(ahora)
                e.sinEmpezarHasta = nil
            }
        } else {
            let estimar = estado.debeEstimarInicio(ahora)
            mutar { e in
                e.ultimaSenalFin = ahora
                e.sinEmpezarHasta = nil
            }
            if estimar { nueva = await estimarNoche(ahora) }
        }
        if let nueva {
            if estado.ajustes.avisar { Avisos.esperarSalud(nueva) }
            await anadirMovimientos(nueva.id)
        }
        await sincronizar()
    }

    /// Llegó un final sin inicio: la noche empieza cuando el iPhone quedó quieto.
    private func estimarNoche(_ ahora: Date) async -> Noche? {
        let ultimoFin = estado.noches.map(\.fin).max() ?? .distantPast
        let desde = max(ahora.addingTimeInterval(-Noche.maxima), ultimoFin)
        let actividades = await Movimiento.actividades(desde: desde, hasta: ahora)
        guard let bloque = Quietud.bloque(actividades, desde: desde, hasta: ahora), estado.sesion == nil else { return nil }
        let noche = Noche(inicio: bloque.start, fin: ahora, origen: .estimado)
        mutar { $0.noches.append(noche) }
        return noche
    }

    /// No llegó el final de una noche anterior: acaba cuando el iPhone dejó de estar quieto.
    @discardableResult
    private func cerrarAbandonada(_ ahora: Date) async -> Noche? {
        guard estado.sesionAbandonada(ahora), let sesion = estado.sesion else { return nil }
        let fin = estado.ajustes.estimar ? await finEstimado(sesion, ahora) : nil
        guard estado.sesion == sesion else { return nil }
        var noche: Noche?
        mutar { e in
            if let fin {
                noche = e.terminar(fin, estimado: true)
            } else if sesion.pausadaDesde != nil {
                noche = e.terminar(ahora)
            } else {
                // Sin datos no se inventa una hora: queda «Sin registro» y se puede añadir a mano.
                e.sesion = nil
            }
        }
        if let noche { await anadirMovimientos(noche.id) }
        return noche
    }

    private func finEstimado(_ sesion: Sesion, _ ahora: Date) async -> Date? {
        let hasta = min(ahora, sesion.inicio.addingTimeInterval(Noche.maxima))
        let actividades = await Movimiento.actividades(desde: sesion.inicio, hasta: hasta)
        guard let bloque = Quietud.bloque(actividades, desde: sesion.inicio, hasta: hasta), bloque.end < hasta else { return nil }
        return bloque.end
    }

    private func anadirMovimientos(_ id: UUID) async {
        guard let noche = estado.noches.first(where: { $0.id == id }) else { return }
        let actividades = await Movimiento.actividades(desde: noche.inicio, hasta: noche.fin)
        guard !actividades.isEmpty else { return }
        let marcas = Quietud.movimientos(actividades, desde: noche.inicio, hasta: noche.fin)
        let despiertos = Quietud.despiertos(actividades, desde: noche.inicio, hasta: noche.fin)
        mutar { e in
            guard let i = e.noches.firstIndex(where: { $0.id == id }), e.noches[i].inicio == noche.inicio, e.noches[i].fin == noche.fin else { return }
            if e.noches[i].movimientos.isEmpty { e.noches[i].movimientos = marcas }
            // Una vez calculados no cambian: puede que Salud ya los tenga.
            if e.noches[i].despiertos == nil { e.noches[i].despiertos = despiertos }
        }
    }

    // MARK: Botones

    func pausar() async {
        mutar { $0.pausar(ahora()) }
        await sincronizar()
    }

    func reanudar() async {
        mutar { $0.reanudar(ahora()) }
        await sincronizar()
    }

    func meVoyADormir() async {
        mutar { $0.empezar(ahora(), origen: .manual) }
        await sincronizar()
    }

    @discardableResult
    func desperte() async -> Noche? {
        let ahora = ahora()
        var noche: Noche?
        mutar { e in
            if let levante = levanteEstimado, e.faltaFin(ahora) {
                noche = e.terminar(levante, estimado: true)
            } else {
                noche = e.terminar(ahora)
            }
        }
        await trasCerrar(noche)
        return noche
    }

    @discardableResult
    func parar() async -> Noche? {
        let ahora = ahora()
        var noche: Noche?
        mutar { e in
            noche = e.terminar(ahora)
            e.sinEmpezarHasta = ahora.addingTimeInterval(Estado.abandono)
        }
        await trasCerrar(noche)
        return noche
    }

    func descartar() async {
        let ahora = ahora()
        mutar { e in
            e.sesion = nil
            e.sinEmpezarHasta = ahora.addingTimeInterval(Estado.abandono)
        }
        await sincronizar()
    }

    private func trasCerrar(_ noche: Noche?) async {
        await sincronizar()
        if let noche { await anadirMovimientos(noche.id) }
    }

    // MARK: Noches

    func corregir(_ id: UUID, _ intervalo: DateInterval) {
        mutar { e in
            guard let i = e.noches.firstIndex(where: { $0.id == id }) else { return }
            e.noches[i].corregir(inicio: intervalo.start, fin: intervalo.end)
        }
    }

    func anadir(_ intervalo: DateInterval) {
        mutar { $0.noches.append(Noche(inicio: intervalo.start, fin: intervalo.end, origen: .manual)) }
    }

    func borrar(_ id: UUID) {
        Avisos.olvidarSalud()
        mutar { $0.noches.removeAll { $0.id == id } }
    }

    func cambiar(_ cambio: (inout Ajustes) -> Void) {
        mutar { cambio(&$0.ajustes) }
    }

    /// Deshace el último cambio solo si nada más ha tocado el estado desde entonces.
    func restaurar(_ anterior: Estado, siSigue actual: Estado) async {
        guard estado == actual else { return }
        mutar { $0 = anterior }
        await sincronizar()
    }

    // MARK: Salud

    func tramosPendientes() -> [Tramo] { estado.pendientes }
    func despertaresPendientes() -> [Tramo] { estado.despertaresPendientes }

    func tramos(_ ids: [String]) -> [Tramo] {
        estado.noches.flatMap { $0.tramos + $0.despertares }.filter { ids.contains($0.id) }
    }

    func confirmar(tramo id: String) async {
        mutar { $0.confirmar(tramo: id) }
        if let noche = estado.noches.first(where: { $0.guardados.contains(id) }), noche.enSalud, noche.tramos.contains(where: { $0.id == id }),
           noche.id == estado.noches.max(by: { $0.fin < $1.fin })?.id {
            await Avisos.guardadoEnSalud(noche)
        }
    }

    // MARK: Ciclo de vida

    /// Al abrir la app: recupera lo que las señales no hayan podido hacer.
    func activar() async {
        guard !esDemo else { return }
        if !legible { cargar() }
        let ahora = ahora()
        if let sesion = estado.sesion, ahora.timeIntervalSince(sesion.inicio) > Noche.maxima {
            await cerrarAbandonada(ahora)
        }
        if let sesion = estado.sesion, estado.faltaFin(ahora) {
            levanteEstimado = await finEstimado(sesion, ahora)
        } else {
            levanteEstimado = nil
        }
        // iOS guarda siete días de movimiento: se completan las noches que aún caben enteras.
        for noche in estado.noches where noche.despiertos == nil && ahora.timeIntervalSince(noche.inicio) < 6.5 * 24 * 3600 {
            await anadirMovimientos(noche.id)
        }
        await sincronizar()
    }

    func sincronizar() async {
        guard !esDemo else { return }
        reprogramar()
        await EnVivo.sincronizar(estado)
    }

    private func reprogramar() {
        Avisos.reprogramar(estado.avisos(ahora(), caduca: Caducidad.fecha))
    }

    private func mutar(_ cambio: (inout Estado) -> Void) {
        if !legible { cargar() }
        var nuevo = estado
        cambio(&nuevo)
        guard nuevo != estado else { return }
        let ajustesCambiados = nuevo.ajustes != estado.ajustes
        estado = nuevo
        guardar()
        if ajustesCambiados, !esDemo { reprogramar() }
    }

    // MARK: Disco

    private func cargar() {
        guard let archivo, FileManager.default.fileExists(atPath: archivo.path) else { return }
        do {
            let datos = try Data(contentsOf: archivo)
            legible = true
            do {
                estado = try JSONDecoder().decode(Estado.self, from: datos)
            } catch {
                // No se pisa un archivo que no se entiende: se aparta.
                let copia = archivo.deletingPathExtension().appendingPathExtension("danado.json")
                try? FileManager.default.removeItem(at: copia)
                try? FileManager.default.moveItem(at: archivo, to: copia)
            }
        } catch {
            // Tras reiniciar y antes del primer desbloqueo iOS no deja leerlo. No hay que sobrescribirlo.
            legible = false
        }
    }

    private func guardar() {
        guard let archivo, legible else { return }
        do {
            let datos = try JSONEncoder().encode(estado)
            try datos.write(to: archivo, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        } catch {
            NSLog("Manta no pudo guardar: \(error)")
        }
    }
}
