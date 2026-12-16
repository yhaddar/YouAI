import AppKit
import SwiftUI

@MainActor
final class MascotPanelController {
    private var panel: NSPanel?

    func show() {
        guard panel == nil else { panel?.orderFrontRegardless(); return }
        let content = ChatView()
        let hosting = NSHostingView(rootView: content)
        let window = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 380, height: 560),
            styleMask: [.titled, .closable, .nonactivatingPanel, .fullSizeContentView],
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
        window.contentView = hosting
        window.center()
        window.orderFrontRegardless()
        panel = window
    }
}
