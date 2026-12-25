import SwiftUI

extension Color {
    init(hex: UInt32, a: Double = 1) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xff) / 255, green: Double(hex >> 8 & 0xff) / 255,
                  blue: Double(hex & 0xff) / 255, opacity: a)
    }
}

extension Font {
    static func titular(_ t: CGFloat, _ estilo: TextStyle = .largeTitle) -> Font {
        .custom("WixMadeforDisplay-ExtraBold", size: t, relativeTo: estilo)
    }
    static func texto(_ t: CGFloat = 16, _ peso: Peso = .normal) -> Font {
        .custom(peso.rawValue, size: t, relativeTo: .body)
    }
    enum Peso: String {
        case normal = "WixMadeforText-Regular"
        case semi = "WixMadeforText-SemiBold"
        case fuerte = "WixMadeforText-Bold"
    }
}
