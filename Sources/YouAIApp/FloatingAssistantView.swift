import SwiftUI
import AppKit

struct FloatingAssistantView: View {
    @ObservedObject var model: ChatViewModel
    @State private var expanded = false

    var body: some View {
        Group {
            if expanded {
                VStack(spacing: 0) {
                    HStack(spacing: 10) {
                        MascotAvatar(mood: model.mood).frame(width: 34, height: 34)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("AI Assistant").font(.system(size: 14, weight: .semibold))
                            Text(model.isThinking ? "Working…" : model.mood.title)
                                .font(.system(size: 11)).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button { withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) { expanded = false } } label: {
                            Image(systemName: "chevron.down").font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.secondary).frame(width: 30, height: 30)
                                .background(.white.opacity(0.07), in: Circle())
                        }.buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16).padding(.vertical, 12)
                    .background(.white.opacity(0.035))

                    ChatView(model: model)
                        .frame(width: 420, height: 500)
                }
                .frame(width: 420, height: 560)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(.white.opacity(0.17), lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                .shadow(color: YouAITheme.deepMaroon.opacity(0.45), radius: 28, y: 12)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            } else {
                MascotLauncherView(model: model) {
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) { expanded = true }
                }
                .transition(.scale(scale: 0.82).combined(with: .opacity))
            }
        }
        .background(WindowSizeSynchronizer(expanded: expanded).frame(width: 0, height: 0))
        .animation(.spring(response: 0.38, dampingFraction: 0.84), value: expanded)
        .onReceive(NotificationCenter.default.publisher(for: .youAIExpandAssistant)) { _ in
            withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) { expanded = true }
        }
        .onReceive(NotificationCenter.default.publisher(for: .youAICollapseAssistant)) { _ in
            withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) { expanded = false }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { notification in
            guard let window = notification.object as? NSWindow,
                  window.title == "AI Assistant",
                  expanded else { return }
            withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                expanded = false
            }
        }
    }
}

private struct WindowSizeSynchronizer: NSViewRepresentable {
    let expanded: Bool

    func makeNSView(context: Context) -> NSView { NSView(frame: .zero) }

    func updateNSView(_ view: NSView, context: Context) {
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            let size = expanded ? NSSize(width: 420, height: 560) : NSSize(width: 88, height: 88)
            guard window.frame.size != size else { return }
            var frame = window.frame
            frame.origin.y += frame.height - size.height
            frame.size = size
            window.setFrame(frame, display: true, animate: true)
        }
    }
}
