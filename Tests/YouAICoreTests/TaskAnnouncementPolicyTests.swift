import XCTest
@testable import YouAICore

final class TaskAnnouncementPolicyTests: XCTestCase {
    func testAnnouncesSuccessfulTaskWhenNotificationsAreEnabled() {
        XCTAssertTrue(TaskAnnouncementPolicy.shouldAnnounce(
            outcome: .succeeded, isSessionLocked: false,
            notificationsEnabled: true, speechEnabled: false
        ))
    }

    func testAnnouncesFailedTaskWhenSpeechIsEnabled() {
        XCTAssertTrue(TaskAnnouncementPolicy.shouldAnnounce(
            outcome: .failed, isSessionLocked: false,
            notificationsEnabled: false, speechEnabled: true
        ))
    }

    func testSuppressesAllAnnouncementsWhileScreenIsLocked() {
        XCTAssertFalse(TaskAnnouncementPolicy.shouldAnnounce(
            outcome: .succeeded, isSessionLocked: true,
            notificationsEnabled: true, speechEnabled: true
        ))
    }

    func testSuppressesAnnouncementWhenTheUserSessionIsInactive() {
        XCTAssertFalse(TaskAnnouncementPolicy.shouldAnnounce(
            outcome: .succeeded, isSessionLocked: false, isSessionActive: false,
            notificationsEnabled: true, speechEnabled: true
        ))
    }

    func testSuppressesAnnouncementWhenBothChannelsAreDisabled() {
        XCTAssertFalse(TaskAnnouncementPolicy.shouldAnnounce(
            outcome: .failed, isSessionLocked: false,
            notificationsEnabled: false, speechEnabled: false
        ))
    }

    func testNotificationBodyDoesNotContainTaskSummary() {
        let success = TaskAnnouncementPolicy.notificationBody(for: .succeeded)
        let failure = TaskAnnouncementPolicy.notificationBody(for: .failed)

        XCTAssertEqual(success, "Your task is complete. Open the assistant to view the result.")
        XCTAssertEqual(failure, "The assistant couldn't complete the task. Open it to review the result.")
        XCTAssertFalse(success.localizedCaseInsensitiveContains("report.pdf"))
        XCTAssertFalse(failure.localizedCaseInsensitiveContains("secret"))
    }
}
