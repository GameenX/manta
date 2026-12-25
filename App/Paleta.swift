import SwiftUI

/// Los colores siguen a la noche: vino al acostarse, solo rojo tenue a oscuras, claro al despertar.
struct Paleta: Equatable {
    var fondo, tinta, suave, tarjeta, linea, acento, sobre: Color
    var manta, pliegue, embozo, barra, hoja, marca: Color
    var barraActiva: Color
    var pieDeManta: Color
    var tira, rango, bordeRango: Color
    var avisoBoton, avisoTexto: Color
    var oscura: Bool

    static let espera = Paleta(
        fondo: Color(hex: 0x54203a), tinta: Color(hex: 0xffe9e2), suave: Color(hex: 0xecc0bd),
        tarjeta: Color(hex: 0xffffff, a: 0.10), linea: Color(hex: 0xffffff, a: 0.17),
        acento: Color(hex: 0xffd9cd), sobre: Color(hex: 0x3d1022),
        manta: Color(hex: 0xa33f57), pliegue: Color(hex: 0x8a3049), embozo: Color(hex: 0xf7cdc1),
        barra: Color(hex: 0x6d2b45), hoja: Color(hex: 0x6a2a44), marca: Color(hex: 0x54203a),
        barraActiva: Color(hex: 0xffffff, a: 0.10), pieDeManta: Color(hex: 0xffe9e2),
        tira: Color(hex: 0xa33f57), rango: Color(hex: 0xa33f57), bordeRango: Color(hex: 0xf7cdc1),
        avisoBoton: Color(hex: 0x3d1022), avisoTexto: Color(hex: 0xffd9cd), oscura: true)

    static let noche = Paleta(
        fondo: Color(hex: 0x120305), tinta: Color(hex: 0xea806b), suave: Color(hex: 0xc4695a),
        tarjeta: Color(hex: 0xff6a4a, a: 0.08), linea: Color(hex: 0xff6a4a, a: 0.17),
        acento: Color(hex: 0x5a1a1c), sobre: Color(hex: 0xff9d88),
        manta: Color(hex: 0x2b090d), pliegue: Color(hex: 0x210609), embozo: Color(hex: 0x54191c),
        barra: Color(hex: 0x26090c), hoja: Color(hex: 0x26090c), marca: Color(hex: 0x120305),
        barraActiva: Color(hex: 0xff6a4a, a: 0.08), pieDeManta: Color(hex: 0xc4695a),
        tira: Color(hex: 0x54191c), rango: Color(hex: 0x54191c), bordeRango: Color(hex: 0x8c352e),
        avisoBoton: Color(hex: 0xff9d88), avisoTexto: Color(hex: 0x2b090d), oscura: true)

    static let manana = Paleta(
        fondo: Color(hex: 0xd9e8ee), tinta: Color(hex: 0x35101d), suave: Color(hex: 0x6e4350),
        tarjeta: Color(hex: 0xffffff, a: 0.66), linea: Color(hex: 0x35101d, a: 0.13),
        acento: Color(hex: 0x8a2c46), sobre: .white,
        manta: Color(hex: 0xa33f57), pliegue: Color(hex: 0x8a3049), embozo: Color(hex: 0xfff3ee),
        barra: .white, hoja: .white, marca: .white,
        barraActiva: Color(hex: 0xd9e8ee), pieDeManta: Color(hex: 0x6e4350),
        tira: Color(hex: 0xa33f57), rango: Color(hex: 0xa33f57), bordeRango: Color(hex: 0xf0aa9d),
        avisoBoton: .white, avisoTexto: Color(hex: 0x8a2c46), oscura: false)

    static func de(_ fase: Fase) -> Paleta {
        switch fase {
        case .espera: .espera
        case .durmiendo, .pausa: .noche
        case .hecha: .manana
        }
    }
}

extension EnvironmentValues {
    @Entry var paleta = Paleta.espera
    @Entry var ahora = Date()
}
