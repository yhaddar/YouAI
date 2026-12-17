import AppKit
import SwiftUI

@MainActor
final class MascotPanelController: NSObject, NSWindowDelegate {
    private let model = ChatViewModel()
    private var mascotPanel: NSPanel?
    private var chatPanel: NSPanel?

    override init() {
        super.init()
    }

    func show() {
        showMascot()
    }

    func showMascot() {
        guard mascotPanel == nil else {
            mascotPanel?.orderFrontRegardless()
            return
        }

        let content = MascotLauncherView(model: model) { [weak self] in
            self?.showChat()
        }
        let window = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 92, height: 104),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        window.title = "YouAI Mascot"
        window.isFloatingPanel = true
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.isMovableByWindowBackground = true
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.becomesKeyOnlyIfNeeded = true
        window.contentView = NSHostingView(rootView: content)

        if !window.setFrameUsingName("YouAI.Mascot") {
            if let visibleFrame = NSScreen.main?.visibleFrame {
                window.setFrameOrigin(NSPoint(x: visibleFrame.maxX - 120, y: visibleFrame.minY + 100))
            } else {
                window.center()
            }
        }
        window.setFrameAutosaveName("YouAI.Mascot")
        window.orderFrontRegardless()
        mascotPanel = window
    }

    func showChat() {
        guard chatPanel == nil else {
            chatPanel?.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 640),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "YouAI"
        window.delegate = self
        window.titlebarAppearsTransparent = true
        window.isFloatingPanel = true
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.isMovableByWindowBackground = true
        window.contentView = NSHostingView(rootView: ChatView(model: model))

        if !window.setFrameUsingName("YouAI.ChatPanel") {
            window.center()
        }
        window.setFrameAutosaveName("YouAI.ChatPanel")
        window.orderFrontRegardless()
        chatPanel = window
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowWillClose(_ notification: Notification) {
        guard let closingWindow = notification.object as? NSWindow else { return }
        if closingWindow === chatPanel {
            chatPanel = nil
        }
        if closingWindow === mascotPanel {
            mascotPanel = nil
        }
    }
}
