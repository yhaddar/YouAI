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

    func testSuppressesAnnouncementWhenBothChannelsAreDisabled() {
        XCTAssertFalse(TaskAnnouncementPolicy.shouldAnnounce(
            outcome: .failed, isSessionLocked: false,
            notificationsEnabled: false, speechEnabled: false
        ))
    }
}
