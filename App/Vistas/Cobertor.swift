import SwiftUI

/// La manta del fondo. Las curvas están en un lienzo de 400 × 860 que se estira a la pantalla.
private struct Trazo: Shape {
    let dibujar: @Sendable (inout Path) -> Void

    func path(in rect: CGRect) -> Path {
        var p = Path()
        dibujar(&p)
        return p.applying(CGAffineTransform(scaleX: rect.width / 400, y: rect.height / 860))
    }
}

private func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

struct Cobertor: View {
    @Environment(\.paleta) private var c

    var body: some View {
        ZStack {
            Trazo { p in
                p.move(to: pt(0, 46))
                p.addCurve(to: pt(220, 30), control1: pt(70, 6), control2: pt(150, 4))
                p.addCurve(to: pt(400, 22), control1: pt(290, 56), control2: pt(350, 52))
                p.addLine(to: pt(400, 860)); p.addLine(to: pt(0, 860)); p.closeSubpath()
            }.fill(c.manta)
            Trazo { p in
                p.move(to: pt(0, 330))
                p.addCurve(to: pt(210, 420), control1: pt(90, 250), control2: pt(150, 300))
                p.addCurve(to: pt(400, 610), control1: pt(270, 540), control2: pt(330, 640))
                p.addLine(to: pt(400, 860)); p.addLine(to: pt(0, 860)); p.closeSubpath()
            }.fill(c.pliegue)
            Trazo { p in
                for y: CGFloat in [210, 350, 490, 630] {
                    p.move(to: pt(-20, y))
                    p.addCurve(to: pt(420, y - 60), control1: pt(90, y - 60), control2: pt(260, y + 30))
                }
                p.move(to: pt(70, 90)); p.addCurve(to: pt(80, 860), control1: pt(50, 300), control2: pt(110, 520))
                p.move(to: pt(200, 100)); p.addCurve(to: pt(200, 860), control1: pt(180, 310), control2: pt(230, 520))
                p.move(to: pt(325, 90)); p.addCurve(to: pt(325, 860), control1: pt(305, 300), control2: pt(355, 520))
            }.stroke(c.embozo.opacity(0.28), style: StrokeStyle(lineWidth: 1.5, dash: [7, 6]))
            Trazo { p in
                p.move(to: pt(0, 46))
                p.addCurve(to: pt(220, 30), control1: pt(70, 6), control2: pt(150, 4))
                p.addCurve(to: pt(400, 22), control1: pt(290, 56), control2: pt(350, 52))
                p.addLine(to: pt(400, 78))
                p.addCurve(to: pt(214, 86), control1: pt(340, 112), control2: pt(280, 104))
                p.addCurve(to: pt(0, 104), control1: pt(148, 68), control2: pt(70, 66))
                p.closeSubpath()
            }.fill(c.embozo)
            Trazo { p in
                p.move(to: pt(0, 92))
                p.addCurve(to: pt(217, 75), control1: pt(70, 54), control2: pt(150, 56))
                p.addCurve(to: pt(400, 67), control1: pt(284, 94), control2: pt(340, 99))
            }.stroke(c.manta.opacity(0.5), lineWidth: 2)
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    /// Cuánto baja la manta, como fracción de la pantalla.
    static func altura(_ fase: Fase) -> CGFloat {
        switch fase {
        case .espera: 0.58
        case .durmiendo: 0.44
        case .pausa: 0.54
        case .hecha: 0.86
        }
    }
}
