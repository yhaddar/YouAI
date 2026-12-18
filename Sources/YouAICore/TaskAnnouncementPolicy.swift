import Foundation

public enum TaskAnnouncementOutcome: Equatable, Sendable {
    case succeeded
    case failed
}

public enum TaskAnnouncementPolicy {
    public static func shouldAnnounce(
        outcome: TaskAnnouncementOutcome,
        isSessionLocked: Bool,
        isSessionActive: Bool = true,
        notificationsEnabled: Bool,
        speechEnabled: Bool
    ) -> Bool {
        guard !isSessionLocked, isSessionActive else { return false }
        return notificationsEnabled || speechEnabled
    }

    /// Notification Center may display previews outside the app. Keep task details
    /// out of the notification body; the full summary is spoken only in-session.
    public static func notificationBody(for outcome: TaskAnnouncementOutcome) -> String {
        switch outcome {
        case .succeeded:
            return "Your task is complete. Open the assistant to view the result."
        case .failed:
            return "The assistant couldn't complete the task. Open it to review the result."
        }
    }
}
