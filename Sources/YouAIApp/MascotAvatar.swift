import SwiftUI

enum YouAITheme {
    static let maroon = Color(red: 0.59, green: 0.13, blue: 0.20)
    static let deepMaroon = Color(red: 0.20, green: 0.055, blue: 0.075)
    static let panelMaterial = AnyShapeStyle(.ultraThinMaterial)
    static let composerMaterial = AnyShapeStyle(.regularMaterial)
    static let gradient = LinearGradient(
        colors: [Color(red: 0.73, green: 0.23, blue: 0.31), deepMaroon],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

struct MascotAvatar: View {
    let mood: MascotMood

    private var isAnimating: Bool {
        switch mood {
        case .thinking, .working, .greeting, .success: true
        case .awaitingApproval, .error, .idle: false
        }
    }

    private var symbol: String {
        switch mood {
        case .greeting: "sparkles"
        case .thinking: "brain.head.profile"
        case .working: "waveform"
        case .awaitingApproval: "hand.raised.fill"
        case .success: "checkmark"
        case .error: "exclamationmark"
        case .idle: "sparkles"
        }
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isAnimating)) { timeline in
            let phase = timeline.date.timeIntervalSinceReferenceDate
            let pulse = isAnimating ? 1.0 + 0.035 * sin(phase * 3.0) : 1.0
            ZStack {
                Circle().fill(YouAITheme.maroon.opacity(0.30)).blur(radius: 12).padding(-7)
                Circle()
                    .fill(YouAITheme.gradient)
                    .overlay(Circle().stroke(.white.opacity(0.48), lineWidth: 1.2))
                    .overlay {
                        Image(systemName: symbol)
                            .font(.system(size: 27, weight: .semibold, design: .rounded))
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(.white)
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .shadow(color: YouAITheme.maroon.opacity(0.45), radius: 12, y: 4)
            }
            .scaleEffect(pulse)
        }
        .accessibilityLabel("AI assistant, \(mood.title)")
    }
}
