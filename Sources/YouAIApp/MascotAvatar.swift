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
    var iconSize: CGFloat = 58

    private var isAnimating: Bool {
        switch mood {
        case .thinking, .working, .greeting, .success: true
        case .awaitingApproval, .error, .idle: false
        }
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isAnimating)) { timeline in
            let phase = timeline.date.timeIntervalSinceReferenceDate
            let pulse = isAnimating ? 1.0 + 0.025 * sin(phase * 3.0) : 1.0

            Image("AssistantIcon")
                .resizable()
                .renderingMode(.original)
                .scaledToFit()
                .frame(width: iconSize, height: iconSize)
                .scaleEffect(pulse)
        }
        .accessibilityLabel("AI assistant, \(mood.title)")
    }
}
