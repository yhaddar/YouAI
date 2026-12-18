import SwiftUI
import AppKit
import UserNotifications

@main
struct YouAIApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            SettingsView()
                .frame(width: 540, height: 760)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, UNUserNotificationCenterDelegate {
    private var panelController: MascotPanelController?
    private var statusItem: NSStatusItem?
    private var settingsWindow: NSWindow?
    private var userRequestedQuit = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        UNUserNotificationCenter.current().delegate = self
        TaskCompletionAnnouncer.shared.start()
        _ = TaskHistoryStore.shared
        let controller = MascotPanelController()
        panelController = controller
        controller.show()
        installMenuBarItem()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        // Only intercept the assistant's explicit menu-bar Quit command. System
        // logout/shutdown must not be blocked by a task-warning dialog.
        guard userRequestedQuit, panelController?.hasPendingWork == true else { return .terminateNow }
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Assistant work is still pending"
        alert.informativeText = "Quitting now stops the active task. An action already in progress may have completed; YouAI will mark interrupted work for manual checking and will never replay it automatically. Queued prompts remain encrypted and wait for you after relaunch."
        alert.addButton(withTitle: "Keep Running")
        alert.addButton(withTitle: "Quit and Stop Tasks")
        if alert.runModal() == .alertFirstButtonReturn {
            userRequestedQuit = false
            return .terminateCancel
        }
        return .terminateNow
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        let taskID = (userInfo["taskID"] as? String).flatMap(UUID.init(uuidString:))
        let resultActionID = userInfo["resultActionID"] as? String
        completionHandler()
        Task { @MainActor [weak self] in
            guard let self else { return }
            NSApp.activate(ignoringOtherApps: true)
            self.panelController?.showChat(focusTaskID: taskID)
            _ = TaskCompletionAnnouncer.shared.performResultAction(id: resultActionID)
        }
    }

    private func installMenuBarItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let assistantIcon = NSImage(named: "AssistantIcon") ?? NSImage(systemSymbolName: "sparkles", accessibilityDescription: "AI Assistant")
        assistantIcon?.size = NSSize(width: 18, height: 18)
        assistantIcon?.isTemplate = false
        item.button?.image = assistantIcon
        item.button?.image?.accessibilityDescription = "AI Assistant"
        let menu = NSMenu()

        let showChat = NSMenuItem(title: "Open Assistant", action: #selector(showPanel), keyEquivalent: "")
        showChat.target = self
        menu.addItem(showChat)

        let showMascot = NSMenuItem(title: "Show Assistant", action: #selector(showMascot), keyEquivalent: "")
        showMascot.target = self
        menu.addItem(showMascot)

        let settings = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        settings.keyEquivalentModifierMask = [.command]
        menu.addItem(settings)
        menu.addItem(.separator())

        let quit = NSMenuItem(title: "Quit Assistant", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        item.menu = menu
        statusItem = item
    }

    @objc private func showPanel() {
        panelController?.showChat()
    }

    @objc private func showMascot() {
        panelController?.showMascot()
    }

    @objc private func openSettings() {
        if settingsWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 540, height: 760),
                styleMask: [.titled, .closable, .miniaturizable, .resizable],
                backing: .buffered,
                defer: false
            )
            window.title = "Assistant Settings"
            window.center()
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.contentView = NSHostingView(rootView: SettingsView(
                onClose: { [weak self] in self?.settingsWindow?.close() },
                onHide: { [weak self] in self?.settingsWindow?.miniaturize(nil) }
            ).frame(minWidth: 500, minHeight: 650))
            settingsWindow = window
        }
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        guard let closedWindow = notification.object as? NSWindow,
              closedWindow === settingsWindow else { return }
        settingsWindow = nil
        NSApp.setActivationPolicy(.accessory)
    }

    @objc private func quit() {
        userRequestedQuit = true
        NSApp.terminate(nil)
    }
}
