import SwiftUI
import AppKit

struct FloatingAssistantView: View {
    @ObservedObject var model: ChatViewModel
    @State private var expanded = false
    @State private var assistantWindow: NSWindow?
    @State private var lastDragTranslation: CGSize = .zero

    private func moveWindow(with translation: CGSize) {
        guard let window = assistantWindow else { return }
        let deltaX = translation.width - lastDragTranslation.width
        let deltaY = translation.height - lastDragTranslation.height
        lastDragTranslation = translation
        var origin = window.frame.origin
        origin.x += deltaX
        origin.y -= deltaY
        window.setFrameOrigin(origin)
    }

    private func finishWindowDrag() {
        lastDragTranslation = .zero
    }

    private var windowDragGesture: some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { moveWindow(with: $0.translation) }
            .onEnded { _ in finishWindowDrag() }
    }

    private var assistantWidth: CGFloat {
        let available = NSScreen.main?.visibleFrame.width ?? 444
        return min(420, max(320, available - 24))
    }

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
                    .contentShape(Rectangle())
                    .simultaneousGesture(windowDragGesture)

                    ChatView(model: model, showsHeader: false)
                        .frame(width: assistantWidth, height: 500)
                }
                .frame(width: assistantWidth, height: 560)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(.white.opacity(0.17), lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                .shadow(color: YouAITheme.deepMaroon.opacity(0.45), radius: 28, y: 12)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            } else {
                MascotLauncherView(model: model) {
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) { expanded = true }
                }
                .simultaneousGesture(windowDragGesture)
                .transition(.scale(scale: 0.82).combined(with: .opacity))
            }
        }
        .background {
            WindowAccessor { assistantWindow = $0 }
                .frame(width: 0, height: 0)
            WindowSizeSynchronizer(expanded: expanded)
                .frame(width: 0, height: 0)
        }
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
            let available = NSScreen.main?.visibleFrame.width ?? 444
            let expandedWidth = min(420, max(320, available - 24))
            let size = expanded ? NSSize(width: expandedWidth, height: 560) : NSSize(width: 88, height: 88)
            guard window.frame.size != size else { return }
            var frame = window.frame
            frame.origin.x += frame.width - size.width
            frame.origin.y += frame.height - size.height
            frame.size = size
            if let visible = window.screen?.visibleFrame ?? NSScreen.main?.visibleFrame {
                frame.origin.x = min(max(frame.origin.x, visible.minX + 12), visible.maxX - size.width - 12)
                frame.origin.y = min(max(frame.origin.y, visible.minY + 12), visible.maxY - size.height - 12)
            }
            window.setFrame(frame, display: true, animate: true)
        }
    }
}


private struct WindowAccessor: NSViewRepresentable {
    let onResolve: (NSWindow?) -> Void

    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        DispatchQueue.main.async { onResolve(view.window) }
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        DispatchQueue.main.async { onResolve(view.window) }
    }
}
