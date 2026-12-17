import SwiftUI

struct MascotLauncherView: View {
    @ObservedObject var model: ChatViewModel
    let onOpenChat: () -> Void

    var body: some View {
        Button(action: onOpenChat) {
            ZStack {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .stroke(.white.opacity(0.28), lineWidth: 1)
                    }
                MascotAvatar(mood: model.mood)
                    .padding(13)
            }
            .frame(width: 88, height: 88)
            .shadow(color: YouAITheme.maroon.opacity(0.30), radius: 18, y: 7)
            .contentShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .buttonStyle(.plain)
        .help("Open AI assistant")
        .accessibilityLabel("Open AI assistant")
    }
}
