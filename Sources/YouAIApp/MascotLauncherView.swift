import SwiftUI

struct MascotLauncherView: View {
    @ObservedObject var model: ChatViewModel
    let onOpenChat: () -> Void

    var body: some View {
        Button(action: onOpenChat) {
            VStack(spacing: 4) {
                MascotAvatar(mood: model.mood)
                    .frame(width: 64, height: 64)
                Text("YouAI")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
            }
            .padding(9)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(.white.opacity(0.35), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.16), radius: 12, y: 5)
        }
        .buttonStyle(.plain)
        .help("Open YouAI chat")
        .accessibilityLabel("Open YouAI chat")
    }
}
