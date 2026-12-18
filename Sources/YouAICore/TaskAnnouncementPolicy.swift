import Foundation

public enum TaskAnnouncementOutcome: Equatable, Sendable {
    case succeeded
    case failed
}

public enum TaskAnnouncementPolicy {
    public static func shouldAnnounce(
        outcome: TaskAnnouncementOutcome,
        isSessionLocked: Bool,
        notificationsEnabled: Bool,
        speechEnabled: Bool
    ) -> Bool {
        guard !isSessionLocked else { return false }
        return notificationsEnabled || speechEnabled
    }
}
