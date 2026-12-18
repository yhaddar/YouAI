import AppKit
import UserNotifications
import YouAICore

@MainActor
final class TaskCompletionAnnouncer {
    static let shared = TaskCompletionAnnouncer()

    private let center = UNUserNotificationCenter.current()
    private var isScreenLocked = false
    private var isSessionActive = true
    private var observers: [NSObjectProtocol] = []
    private let categoryIdentifier = "TASK_COMPLETION"
    private let openResultActionIdentifier = "OPEN_TASK_RESULT"

    private init() {}

    func start() {
        guard observers.isEmpty else { return }
        let openResult = UNNotificationAction(
            identifier: openResultActionIdentifier,
            title: "Open Result",
            options: [.foreground]
        )
        let category = UNNotificationCategory(
            identifier: categoryIdentifier,
            actions: [openResult],
            intentIdentifiers: []
        )
        center.setNotificationCategories([category])
        let distributedCenter = DistributedNotificationCenter.default()
        let locked = distributedCenter.addObserver(
            forName: Notification.Name("com.apple.screenIsLocked"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.isScreenLocked = true
                SpeechOutputManager.shared.stop()
            }
        }
        let unlocked = distributedCenter.addObserver(
            forName: Notification.Name("com.apple.screenIsUnlocked"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.isScreenLocked = false }
        }
        let workspaceCenter = NSWorkspace.shared.notificationCenter
        let sessionResigned = workspaceCenter.addObserver(
            forName: NSWorkspace.sessionDidResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.isSessionActive = false
                SpeechOutputManager.shared.stop()
            }
        }
        let sessionActivated = workspaceCenter.addObserver(
            forName: NSWorkspace.sessionDidBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.isSessionActive = true }
        }
        observers = [locked, unlocked, sessionResigned, sessionActivated]
    }

    func announce(outcome: TaskAnnouncementOutcome, summary: String, taskID: UUID?) {
        let notificationsEnabled = UserDefaults.standard.object(forKey: "notifications.taskCompletions") as? Bool ?? true
        let speechEnabled = UserDefaults.standard.object(forKey: "voice.speakTaskCompletions") as? Bool ?? true
        guard TaskAnnouncementPolicy.shouldAnnounce(
            outcome: outcome,
            isSessionLocked: isScreenLocked,
            isSessionActive: isSessionActive,
            notificationsEnabled: notificationsEnabled,
            speechEnabled: speechEnabled
        ) else { return }

        let message = Self.notificationSafeSummary(summary)
        if speechEnabled {
            let language = UserDefaults.standard.string(forKey: "voice.language") ?? "auto"
            SpeechOutputManager.shared.speak(message, language: language)
        }

        guard notificationsEnabled else { return }
        Task { await deliverNotification(outcome: outcome, taskID: taskID) }
    }

    func authorizationStatus() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    func requestNotificationAuthorization() async -> Bool {
        do {
            return try await center.requestAuthorization(options: [.alert, .sound])
        } catch {
            NSLog("YouAI notification authorization failed: %@", error.localizedDescription)
            return false
        }
    }

    private func deliverNotification(outcome: TaskAnnouncementOutcome, taskID: UUID?) async {
        guard !isScreenLocked, isSessionActive else { return }
        do {
            let settings = await center.notificationSettings()
            guard settings.authorizationStatus == .authorized
                    || settings.authorizationStatus == .provisional
                    else { return }
            guard !isScreenLocked, isSessionActive else { return }

            let content = UNMutableNotificationContent()
            content.title = outcome == .succeeded ? "Task completed" : "Assistant needs your attention"
            content.body = TaskAnnouncementPolicy.notificationBody(for: outcome)
            content.sound = .default
            content.categoryIdentifier = categoryIdentifier
            if let taskID {
                content.userInfo = ["taskID": taskID.uuidString]
            }
            let request = UNNotificationRequest(
                identifier: UUID().uuidString,
                content: content,
                trigger: nil
            )
            try await center.add(request)
        } catch {
            NSLog("YouAI notification delivery failed: %@", error.localizedDescription)
        }
    }

    private static func notificationSafeSummary(_ summary: String) -> String {
        let normalized = summary
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return String(normalized.prefix(240))
    }
}
