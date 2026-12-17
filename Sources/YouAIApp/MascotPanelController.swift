import AppKit
import SwiftUI

@MainActor
final class MascotPanelController {
    private var panel: NSPanel?

    func show() {
        guard panel == nil else { panel?.makeKeyAndOrderFront(nil); return }
        let content = ChatView()
        let hosting = NSHostingView(rootView: content)
        let window = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 380, height: 560),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "YouAI"
        window.titlebarAppearsTransparent = true
        window.isFloatingPanel = true
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.isMovableByWindowBackground = true
        window.minSize = NSSize(width: 340, height: 440)
        window.contentView = hosting
        if !window.setFrameUsingName("YouAI.FloatingPanel") {
            window.center()
        }
        window.setFrameAutosaveName("YouAI.FloatingPanel")
        window.orderFrontRegardless()
        panel = window
    }
}
