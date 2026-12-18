import SwiftUI

// MARK: - Ears

internal struct MascotEarShape: Shape {
    let isLeft: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        if isLeft {
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.12, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.56))
        } else {
            path.move(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.12, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.56))
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - Eyes

internal struct MascotHappyEyeShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY - 2))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.maxY - 2),
            control: CGPoint(x: rect.midX, y: rect.minY - 2)
        )
        return path
    }
}

internal struct MascotCrossEyeShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        return path
    }
}

// MARK: - Mouths

internal enum MascotMouthStyle {
    case smile
    case openO
    case wavy
    case teeth
    case talk
    case frown
    case grin
    case sad
}

internal struct MascotMouthShape: Shape {
    let style: MascotMouthStyle

    func path(in rect: CGRect) -> Path {
        let p: (CGFloat, CGFloat) -> CGPoint = { x, y in
            CGPoint(x: rect.minX + x / 52 * rect.width, y: rect.minY + y / 36 * rect.height)
        }
        var path = Path()
        switch style {
        case .smile:
            path.move(to: p(8, 9))
            path.addQuadCurve(to: p(44, 9), control: p(26, 29))
        case .openO:
            path.addEllipse(in: CGRect(x: p(18, 7).x, y: p(18, 7).y, width: rect.width * 16 / 52, height: rect.height * 20 / 36))
        case .wavy:
            path.move(to: p(9, 18))
            path.addCurve(to: p(43, 14), control1: p(18, 3), control2: p(31, 29))
        case .teeth:
            path = RoundedRectangle(cornerRadius: 6, style: .continuous).path(
                in: CGRect(x: p(9, 9).x, y: p(9, 9).y, width: rect.width * 34 / 52, height: rect.height * 15 / 36)
            )
        case .talk:
            path.addEllipse(in: CGRect(x: p(12, 6).x, y: p(12, 6).y, width: rect.width * 28 / 52, height: rect.height * 22 / 36))
        case .frown:
            path.move(to: p(14, 21))
            path.addQuadCurve(to: p(38, 21), control: p(26, 12))
        case .grin:
            path.move(to: p(4, 7))
            path.addQuadCurve(to: p(48, 7), control: p(26, 32))
            path.closeSubpath()
        case .sad:
            path.move(to: p(8, 26))
            path.addQuadCurve(to: p(44, 26), control: p(26, 6))
        }
        return path
    }
}

internal struct MascotSoundWaveShape: Shape {
    let side: Int

    func path(in rect: CGRect) -> Path {
        var path = Path()
        if side < 0 {
            path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY), control: CGPoint(x: rect.minX, y: rect.midY))
        } else {
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.midY))
        }
        return path
    }
}

internal struct MascotRingShape: Shape {
    func path(in rect: CGRect) -> Path {
        Path(ellipseIn: rect)
    }
}

internal struct MascotSparkleShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}
