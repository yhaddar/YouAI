import SwiftUI

struct MascotLauncherView: View {
    @ObservedObject var model: ChatViewModel
    let onOpenChat: () -> Void

    var body: some View {
        Button(action: onOpenChat) {
            MascotAvatar(mood: model.mood)
                .frame(width: 64, height: 64)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Open AI assistant")
        .accessibilityLabel("Open AI assistant")
    }
}
