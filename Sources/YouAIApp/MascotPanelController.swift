import AppKit
import SwiftUI

private final class FloatingAssistantPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class MascotPanelController: NSObject {
    private let model = ChatViewModel()
    private var assistantPanel: NSPanel?

    func show() {
        guard assistantPanel == nil else {
            assistantPanel?.orderFrontRegardless()
            return
        }

        let window = FloatingAssistantPanel(
            contentRect: NSRect(x: 0, y: 0, width: 88, height: 88),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.title = "AI Assistant"
        window.isFloatingPanel = true
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.isMovableByWindowBackground = true
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.contentView = NSHostingView(rootView: FloatingAssistantView(model: model))

        if !window.setFrameUsingName("YouAI.FloatingAssistant") {
            if let visibleFrame = NSScreen.main?.visibleFrame {
                window.setFrameOrigin(NSPoint(x: visibleFrame.maxX - 120, y: visibleFrame.minY + 100))
            } else {
                window.center()
            }
        }
        window.setFrameAutosaveName("YouAI.FloatingAssistant")
        window.orderFrontRegardless()
        assistantPanel = window
    }
}
