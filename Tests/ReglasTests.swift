import XCTest
@testable import Manta

final class ReglasTests: XCTestCase {
    private let cal = Calendar.current

    /// Minutos desde las 00:00 del 25 de diciembre de 2026.
    private func t(_ minutos: Int) -> Date {
        cal.date(byAdding: .minute, value: minutos, to: cal.date(from: DateComponents(year: 2026, month: 12, day: 25))!)!
    }

    private func nocheNormal() -> Estado {
        var e = Estado()
        e.ultimaSenalInicio = t(1420)
        e.empezar(t(1420), origen: .automatico)
        e.terminar(t(1890))
        return e
    }

    // MARK: Sesión

    func testNocheNormal() {
        let e = nocheNormal()
        XCTAssertNil(e.sesion)
        XCTAssertEqual(e.noches[0].duracion, 470 * 60)
        XCTAssertEqual(e.pendientes.count, 1)
    }

    func testPausaParteLaNocheEnDosMuestras() {
        var e = Estado()
        e.empezar(t(1420), origen: .automatico)
        e.pausar(t(1600))
        XCTAssertEqual(e.sesion?.contado(hasta: t(1610)), 180 * 60)
        e.reanudar(t(1620))
        XCTAssertEqual(e.sesion?.contado(hasta: t(1630)), 190 * 60)
        let n = e.terminar(t(1890))!
        XCTAssertEqual(n.tramos.map(\.inicio), [t(1420), t(1620)])
        XCTAssertEqual(n.tramos.map(\.fin), [t(1600), t(1890)])
        XCTAssertEqual(n.duracion, 450 * 60)
    }

    func testTerminarEnPausaAcabaEnLaPausa() {
        var e = Estado()
        e.empezar(t(1420), origen: .automatico)
        e.pausar(t(1800))
        XCTAssertEqual(e.terminar(t(1890))?.fin, t(1800))
    }

    func testMenosDeDiezMinutosNoEsUnaNoche() {
        var e = Estado()
        e.empezar(t(1420), origen: .automatico)
        XCTAssertNil(e.terminar(t(1425)))
        XCTAssertTrue(e.noches.isEmpty)
        XCTAssertNil(e.sesion)
    }

    // MARK: Salud

    func testConfirmarTramoATramo() {
        var e = Estado()
        e.empezar(t(1420), origen: .automatico)
        e.pausar(t(1600)); e.reanudar(t(1620)); e.terminar(t(1890))
        let ids = e.pendientes.map(\.id)
        e.confirmar(tramo: ids[0])
        XCTAssertEqual(e.pendientes.map(\.id), [ids[1]])
        e.confirmar(tramo: ids[1])
        XCTAssertTrue(e.noches[0].enSalud)
    }

    func testCorregirVuelveADejarPendiente() {
        var e = nocheNormal()
        let viejo = e.pendientes[0].id
        e.confirmar(tramo: viejo)
        e.noches[0].corregir(inicio: t(1430), fin: t(1890))
        XCTAssertFalse(e.noches[0].enSalud)
        e.confirmar(tramo: viejo)
        XCTAssertFalse(e.noches[0].enSalud, "Confirmar la muestra vieja no vale para la nueva")
    }

    // MARK: Señales perdidas

    func testEstimarInicioSoloSiFalta() {
        XCTAssertTrue(Estado().debeEstimarInicio(t(1890)))
        XCTAssertFalse(nocheNormal().debeEstimarInicio(t(1900)))
        var descartada = Estado()
        descartada.sinEmpezarHasta = t(2300)
        XCTAssertFalse(descartada.debeEstimarInicio(t(1890)))
    }

    func testFaltaInicioYFaltaFin() {
        var e = Estado()
        e.ultimaSenalInicio = t(-20)
        XCTAssertFalse(e.faltaInicio(t(1430)))
        XCTAssertTrue(e.faltaInicio(t(1440)))
        e.empezar(t(1420), origen: .automatico)
        XCTAssertFalse(e.faltaInicio(t(1440)))
        XCTAssertFalse(e.faltaFin(t(1900)))
        XCTAssertTrue(e.faltaFin(t(1920)))
    }

    func testAvisos() {
        var e = Estado()
        e.ultimaSenalInicio = t(-20)
        let esperando = e.avisos(t(1400), caduca: nil)
        XCTAssertEqual(esperando.first?.fecha, t(1440))
        e.empezar(t(1420), origen: .automatico)
        let durmiendo = e.avisos(t(1421), caduca: nil)
        XCTAssertFalse(durmiendo.contains { $0.fecha == t(1440) })
        XCTAssertEqual(durmiendo.first { $0.id == "fin" }?.fecha, t(1920))
        e.terminar(t(1890))
        let despues = e.avisos(t(1891), caduca: t(1891 + 3 * 1440))
        XCTAssertEqual(despues.first?.fecha, t(1440 + 1440))
        XCTAssertFalse(despues.contains { $0.id == "fin" })
        XCTAssertEqual(despues.last?.fecha, t(1891 + 2 * 1440))
        e.ajustes.avisar = false
        XCTAssertTrue(e.avisos(t(1891), caduca: nil).isEmpty)
    }

    // MARK: Movimiento

    func testBloqueQuieto() {
        let datos = [
            Actividad(inicio: t(1300), tipo: .desplazamiento),
            Actividad(inicio: t(1380), tipo: .quieto),          // en el sofá
            Actividad(inicio: t(1425), tipo: .desplazamiento),  // a la cama
            Actividad(inicio: t(1432), tipo: .quieto),
            Actividad(inicio: t(1600), tipo: .manipulado),      // mira la hora
            Actividad(inicio: t(1602), tipo: .quieto),
            Actividad(inicio: t(1888), tipo: .desplazamiento),
        ]
        let bloque = Quietud.bloque(datos, desde: t(1200), hasta: t(1890))
        XCTAssertEqual(bloque?.start, t(1432))
        XCTAssertEqual(bloque?.end, t(1888))
        XCTAssertNil(Quietud.bloque([], desde: t(1200), hasta: t(1890)))
        XCTAssertEqual(Quietud.movimientos(datos, desde: t(1420), hasta: t(1890)), [t(1425), t(1600), t(1888)])
    }

    func testDespiertoSoloSiEsClaro() {
        let datos = [
            Actividad(inicio: t(1430), tipo: .quieto),
            Actividad(inicio: t(1500), tipo: .manipulado),      // mira la hora
            Actividad(inicio: t(1502), tipo: .quieto),
            Actividad(inicio: t(1600), tipo: .desplazamiento),  // va al baño y vuelve
            Actividad(inicio: t(1601), tipo: .quieto),
            Actividad(inicio: t(1603), tipo: .desplazamiento),
            Actividad(inicio: t(1604), tipo: .quieto),
            Actividad(inicio: t(1650), tipo: .desplazamiento, segura: false),
            Actividad(inicio: t(1652), tipo: .quieto),
            Actividad(inicio: t(1700), tipo: .manipulado),      // usa el iPhone
            Actividad(inicio: t(1706), tipo: .quieto),
            Actividad(inicio: t(1750), tipo: .manipulado),      // sensor sin datos
            Actividad(inicio: t(1800), tipo: .quieto),
        ]
        XCTAssertEqual(Quietud.despiertos(datos, desde: t(1420), hasta: t(1890)), [
            DateInterval(start: t(1600), end: t(1604)), DateInterval(start: t(1700), end: t(1706)),
        ])
        XCTAssertTrue(Quietud.despiertos([], desde: t(1420), hasta: t(1890)).isEmpty)
    }

    func testDespertaresVanAparteDeLaNoche() {
        var e = Estado()
        e.empezar(t(1420), origen: .automatico)
        e.pausar(t(1600)); e.reanudar(t(1620)); e.terminar(t(1890))
        let duracion = e.noches[0].duracion
        e.noches[0].despiertos = [DateInterval(start: t(1590), end: t(1630)), DateInterval(start: t(1700), end: t(1710))]
        XCTAssertEqual(e.despertaresPendientes.map(\.inicio), [t(1590), t(1620), t(1700)], "La pausa no es un rato despierto")
        XCTAssertEqual(e.noches[0].duracion, duracion)
        e.pendientes.forEach { e.confirmar(tramo: $0.id) }
        XCTAssertTrue(e.noches[0].enSalud)
        XCTAssertEqual(e.despertaresPendientes.count, 3)
        e.despertaresPendientes.forEach { e.confirmar(tramo: $0.id) }
        XCTAssertTrue(e.despertaresPendientes.isEmpty)
    }

    /// Un archivo escrito por la 0.1.3: actualizar no puede perder noches.
    func testLeeNochesDeVersionesAnteriores() throws {
        let json = """
        {"noches":[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","inicio":820000000,"fin":820028200,"pausas":[],\
        "movimientos":[820000600],"origen":"automatico","finEstimado":false,"version":0,"guardados":[]}],\
        "ajustes":{"acostarse":1420,"levantarse":450,"avisar":true,"estimar":true,"liveActivity":true}}
        """
        let e = try JSONDecoder().decode(Estado.self, from: Data(json.utf8))
        XCTAssertEqual(e.noches.count, 1)
        XCTAssertNil(e.noches[0].despiertos)
        XCTAssertEqual(e.pendientes.count, 1)
    }

    // MARK: Pantallas

    func testFases() {
        var e = nocheNormal()
        XCTAssertEqual(e.fase(t(1900)), .hecha)
        XCTAssertEqual(e.fase(t(1440 + 1170)), .hecha)
        XCTAssertEqual(e.fase(t(1440 + 1190)), .espera)
        e.empezar(t(1440 + 1420), origen: .automatico)
        XCTAssertEqual(e.fase(t(1440 + 1421)), .durmiendo)
        e.pausar(t(1440 + 1430))
        XCTAssertEqual(e.fase(t(1440 + 1431)), .pausa)
    }

    func testFilasConHuecos() {
        var e = nocheNormal()
        e.noches.append(Noche(inicio: t(1420 - 2 * 1440), fin: t(1890 - 2 * 1440)))
        let filas = e.filas(7, t(1900))
        XCTAssertEqual(filas.count, 3)
        XCTAssertNil(filas[1].noche)
        XCTAssertEqual(media(filas).noches, 2)
        // Por la tarde aún no falta la noche de hoy.
        XCTAssertEqual(e.filas(7, t(1440 + 1200)).first?.clave, cal.claveNoche(t(1420)))
    }

    func testIntervaloCruzaMedianoche() {
        let clave = cal.claveNoche(t(1420))
        XCTAssertEqual(cal.claveNoche(t(1500)), clave)
        XCTAssertEqual(cal.intervalo(clave: clave, acoste: 1420, levante: 450, ahora: t(1900)), DateInterval(start: t(1420), end: t(1890)))
        XCTAssertEqual(cal.intervalo(clave: clave, acoste: 55, levante: 538, ahora: t(2000))?.start, t(1495))
        XCTAssertNil(cal.intervalo(clave: clave, acoste: 1420, levante: 1425, ahora: t(1900)))
        XCTAssertNil(cal.intervalo(clave: clave, acoste: 1420, levante: 450, ahora: t(1500)), "Aún no ha terminado")
    }

    func testCaducidad() {
        let perfil = Data([0x30, 0x82, 0xff]) + Data("""
        <?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict>\
        <key>ExpirationDate</key><date>2026-12-29T10:00:00Z</date></dict></plist>
        """.utf8) + Data([0x00, 0xff])
        XCTAssertEqual(Caducidad.leer(perfil), ISO8601DateFormatter().date(from: "2026-12-29T10:00:00Z"))
        XCTAssertNil(Caducidad.leer(Data([1, 2, 3])))
    }
}

/// El recorrido que hacen los atajos, con disco de verdad.
@MainActor
final class RegistroTests: XCTestCase {
    private func archivo() -> URL { URL.temporaryDirectory.appending(path: "\(UUID().uuidString).json") }

    private func sesion(haceHoras h: Double, en url: URL) throws {
        var e = Estado()
        e.empezar(Date(timeIntervalSinceNow: -h * 3600), origen: .automatico)
        try JSONEncoder().encode(e).write(to: url)
    }

    func testUnaNocheSinTocarNada() async throws {
        let url = archivo()
        try sesion(haceHoras: 8, en: url)
        let r = Registro(archivo: url)
        await r.senalFin()
        let tramos = r.tramosPendientes()
        XCTAssertEqual(tramos.count, 1)
        XCTAssertEqual(tramos[0].fin.timeIntervalSince(tramos[0].inicio), 8 * 3600, accuracy: 5)
        for t in tramos { await r.confirmar(tramo: t.id) }
        XCTAssertTrue(r.tramosPendientes().isEmpty)
        XCTAssertEqual(Registro(archivo: url).estado, r.estado, "Lo guardado en disco es lo que hay en memoria")
    }

    func testSenalesRepetidas() async {
        let r = Registro(archivo: archivo())
        await r.senalInicio()
        let primera = r.estado.sesion
        XCTAssertNotNil(primera)
        await r.senalInicio()
        XCTAssertEqual(r.estado.sesion, primera)
        await r.senalFin()
        await r.senalFin()
        XCTAssertNil(r.estado.sesion)
        XCTAssertTrue(r.estado.noches.isEmpty)
    }

    func testPararImpideReiniciarEstaNoche() async throws {
        let url = archivo()
        try sesion(haceHoras: 2, en: url)
        let r = Registro(archivo: url)
        await r.parar()
        await r.senalInicio()
        XCTAssertNil(r.estado.sesion)
        await r.senalFin()
        XCTAssertEqual(r.estado.noches.count, 1)
        await r.senalInicio()
        XCTAssertNotNil(r.estado.sesion, "Tras el fin de Sueño, la próxima noche vuelve a ser automática")
        await r.descartar()
    }

    func testDeshacerDescarte() async throws {
        let url = archivo()
        try sesion(haceHoras: 2, en: url)
        let r = Registro(archivo: url)
        let antes = r.estado
        await r.descartar()
        await r.restaurar(antes, siSigue: r.estado)
        XCTAssertNotNil(r.estado.sesion)
        await r.descartar()
    }

    func testSesionDeOtraNocheNoBloqueaLaNueva() async throws {
        let url = archivo()
        try sesion(haceHoras: 24, en: url)
        let r = Registro(archivo: url)
        await r.senalInicio()
        XCTAssertEqual(r.estado.sesion!.inicio.timeIntervalSinceNow, 0, accuracy: 20)
        await r.descartar()
    }

    func testArchivoDanadoSeAparta() throws {
        let url = archivo()
        try Data("{roto".utf8).write(to: url)
        XCTAssertEqual(Registro(archivo: url).estado, Estado())
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.deletingPathExtension().appendingPathExtension("danado.json").path))
    }
}
