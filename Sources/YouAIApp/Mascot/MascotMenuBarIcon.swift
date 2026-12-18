import SwiftUI
import AppKit

/// Static, monochrome 18-point robot-cat icon for menu-bar use.
///
/// The icon has no repeating timeline. Hosts should request a new image only
/// when the assistant state changes, keeping status-item rendering inexpensive.
public struct MascotMenuBarIcon: View {
    public let state: AssistantState

    public init(state: AssistantState) {
        self.state = state
    }

    public var body: some View {
        ZStack {
            MenuEar(left: true)
                .fill(Color.black)
                .frame(width: 6, height: 7)
                .position(x: 5.1, y: 4.2)
            MenuEar(left: false)
                .fill(Color.black)
                .frame(width: 6, height: 7)
                .position(x: 12.9, y: 4.2)

            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .stroke(Color.black, lineWidth: 1.2)
                .frame(width: 14, height: 11)
                .position(x: 9, y: 9.5)

            eyeArtwork
            mouthArtwork

            if state == .thinking || state == .searching || state == .working {
                HStack(spacing: 1.5) {
                    Circle().frame(width: 1.5, height: 1.5)
                    Circle().frame(width: 1.5, height: 1.5)
                    Circle().frame(width: 1.5, height: 1.5)
                }
                .foregroundStyle(Color.black)
                .position(x: 15.1, y: 2.1)
            }

            if state == .waiting {
                Circle()
                    .stroke(Color.black, lineWidth: 0.9)
                    .frame(width: 4.5, height: 4.5)
                    .position(x: 9, y: 16.1)
            }

            if state == .notifying {
                Circle()
                    .fill(Color.black)
                    .frame(width: 3.5, height: 3.5)
                    .position(x: 16.1, y: 2.1)
            }
        }
        .frame(width: 18, height: 18)
        .foregroundStyle(Color.black)
        .accessibilityLabel("YouAI, \(state.accessibilityDescription)")
    }

    @ViewBuilder
    private var eyeArtwork: some View {
        switch state {
        case .error:
            MenuCross().stroke(Color.black, style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
                .frame(width: 3, height: 3).position(x: 6.1, y: 8.7)
            MenuCross().stroke(Color.black, style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
                .frame(width: 3, height: 3).position(x: 11.9, y: 8.7)
        case .listening, .notifying:
            HStack(spacing: 3) {
                Capsule().fill(Color.black).frame(width: 2.6, height: 4)
                Capsule().fill(Color.black).frame(width: 2.6, height: 4)
            }
            .position(x: 9, y: 8.4)
        case .done:
            HStack(spacing: 3) {
                MenuHappyEye().stroke(Color.black, style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
                    .frame(width: 4, height: 2.5)
                MenuHappyEye().stroke(Color.black, style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
                    .frame(width: 4, height: 2.5)
            }
            .position(x: 9, y: 8.6)
        default:
            HStack(spacing: 3) {
                Circle().fill(Color.black).frame(width: 2, height: 2)
                Circle().fill(Color.black).frame(width: 2, height: 2)
            }
            .position(x: 9, y: 8.5)
        }
    }

    @ViewBuilder
    private var mouthArtwork: some View {
        switch state {
        case .speaking, .notifying, .listening:
            Ellipse().fill(Color.black).frame(width: 3.4, height: 3.8).position(x: 9, y: 12.1)
        case .error:
            MenuFrown().stroke(Color.black, style: StrokeStyle(lineWidth: 1, lineCap: .round))
                .frame(width: 4, height: 2).position(x: 9, y: 12.2)
        case .done:
            MenuSmile().stroke(Color.black, style: StrokeStyle(lineWidth: 1, lineCap: .round))
                .frame(width: 5, height: 2.5).position(x: 9, y: 11.8)
        case .waiting:
            Capsule().fill(Color.black).frame(width: 3.5, height: 1).position(x: 9, y: 12)
        default:
            Capsule().fill(Color.black).frame(width: 3, height: 1).position(x: 9, y: 12)
        }
    }

    /// Creates a monochrome template image suitable for an NSStatusItem.
    @MainActor
    public static func nsImage(for state: AssistantState) -> NSImage {
        let renderer = ImageRenderer(content: MascotMenuBarIcon(state: state))
        renderer.scale = 2
        guard let image = renderer.nsImage else {
            let fallback = NSImage(size: NSSize(width: 18, height: 18))
            fallback.isTemplate = true
            return fallback
        }
        image.isTemplate = true
        return image
    }
}

private struct MenuEar: Shape {
    let left: Bool
    func path(in rect: CGRect) -> Path {
        var path = Path()
        if left {
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.2, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        } else {
            path.move(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.2, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        }
        path.closeSubpath()
        return path
    }
}

private struct MenuCross: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: rect.origin)
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        return path
    }
}

private struct MenuHappyEye: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY), control: CGPoint(x: rect.midX, y: rect.minY))
        return path
    }
}

private struct MenuSmile: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY), control: CGPoint(x: rect.midX, y: rect.maxY))
        return path
    }
}

private struct MenuFrown: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY), control: CGPoint(x: rect.midX, y: rect.minY))
        return path
    }
}
