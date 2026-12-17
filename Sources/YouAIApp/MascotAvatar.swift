import SwiftUI

struct MascotAvatar: View {
    let mood: MascotMood

    private var isAnimating: Bool {
        switch mood {
        case .thinking, .working, .greeting, .success: return true
        case .awaitingApproval, .error, .idle: return false
        }
    }

    private var glow: Color {
        switch mood {
        case .greeting, .success: return .cyan
        case .thinking: return .purple
        case .working: return .blue
        case .awaitingApproval: return .orange
        case .error: return .red
        case .idle: return .indigo
        }
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isAnimating)) { timeline in
            let phase = timeline.date.timeIntervalSinceReferenceDate
            let pulse = isAnimating ? 1.0 + 0.045 * sin(phase * 3.2) : 1.0
            let tilt = mood == .working ? sin(phase * 2.4) * 0.08 : 0

            ZStack {
                Circle()
                    .fill(glow.opacity(0.16))
                    .padding(-5)
                    .blur(radius: 5)

                Circle()
                    .fill(
                        LinearGradient(
                            colors: [glow.opacity(0.95), Color.blue.opacity(0.78), Color.indigo],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(alignment: .topLeading) {
                        Circle()
                            .fill(.white.opacity(0.28))
                            .frame(width: 13, height: 8)
                            .blur(radius: 3)
                            .offset(x: 8, y: 7)
                    }
                    .overlay {
                        face
                    }
                    .overlay(Circle().stroke(.white.opacity(0.42), lineWidth: 1))
                    .shadow(color: glow.opacity(0.35), radius: 8, y: 3)
            }
            .scaleEffect(pulse)
            .rotationEffect(.radians(tilt))
        }
        .accessibilityLabel("YouAI mascot: \(mood.title)")
    }

    private var face: some View {
        VStack(spacing: 5) {
            HStack(spacing: 9) {
                eye
                eye
            }
            mouth
                .stroke(.white, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                .frame(width: 13, height: 6)
        }
        .offset(y: 2)
    }

    private var eye: some View {
        Capsule()
            .fill(.white)
            .frame(width: 3.5, height: 6)
    }

    private var mouth: Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: 0))
        path.addQuadCurve(to: CGPoint(x: 13, y: 0), control: CGPoint(x: 6.5, y: 7))
        return path
    }
}
