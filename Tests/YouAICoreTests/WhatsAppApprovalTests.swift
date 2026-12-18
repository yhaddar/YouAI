import XCTest
@testable import YouAICore

final class WhatsAppApprovalTests: XCTestCase {
    func testMessageApprovalBindsExactRecipientAndMessage() {
        let now = Date(timeIntervalSince1970: 1_000)
        var approval = WhatsAppMessageApproval(
            approvalID: "call-1",
            recipient: "Taha Haddar",
            recipientPhoneSuffix: "1234",
            message: "Hello\nHow are you?",
            now: now
        )

        XCTAssertFalse(approval.consume(approvalID: "call-1", recipient: "Taha", recipientPhoneSuffix: "1234", message: "Hello\nHow are you?", now: now))
        XCTAssertFalse(approval.consume(approvalID: "call-1", recipient: "Taha Haddar", recipientPhoneSuffix: "1234", message: "Hello", now: now))
        XCTAssertFalse(approval.consume(approvalID: "call-1", recipient: "Taha Haddar", recipientPhoneSuffix: "9999", message: "Hello\nHow are you?", now: now))
        XCTAssertTrue(approval.consume(approvalID: "call-1", recipient: "Taha Haddar", recipientPhoneSuffix: "1234", message: "Hello\nHow are you?", now: now))
        XCTAssertFalse(approval.consume(approvalID: "call-1", recipient: "Taha Haddar", message: "Hello\nHow are you?", now: now))
    }

    func testMessageApprovalExpires() {
        let now = Date(timeIntervalSince1970: 1_000)
        var approval = WhatsAppMessageApproval(approvalID: "call-1", recipient: "Taha", message: "Hi", now: now, lifetime: 30)
        XCTAssertFalse(approval.consume(approvalID: "call-1", recipient: "Taha", message: "Hi", now: now.addingTimeInterval(31)))
    }

    func testDuplicateVisibleConversationNamesFailClosed() {
        XCTAssertTrue(WhatsAppConversationPolicy.allowsSend(matchingVisibleRows: 1, selectedMatchingRows: 1))
        XCTAssertFalse(WhatsAppConversationPolicy.allowsSend(matchingVisibleRows: 2, selectedMatchingRows: 1))
        XCTAssertFalse(WhatsAppConversationPolicy.allowsSend(matchingVisibleRows: 1, selectedMatchingRows: 0))
        XCTAssertFalse(WhatsAppConversationPolicy.allowsSend(matchingVisibleRows: 2, selectedMatchingRows: 2))
    }

    func testPhoneSuffixMatchingUsesVisibleDigitsAndRejectsInvalidSuffix() {
        XCTAssertTrue(WhatsAppConversationPolicy.matchesPhoneSuffix(in: "+212 6 12 34 5678", suffix: "5678"))
        XCTAssertTrue(WhatsAppConversationPolicy.matchesPhoneSuffix(in: "Taha · 5678", suffix: "5678"))
        XCTAssertFalse(WhatsAppConversationPolicy.matchesPhoneSuffix(in: "+212 6 12 34 5678", suffix: "1234"))
        XCTAssertFalse(WhatsAppConversationPolicy.matchesPhoneSuffix(in: "+212 6 12 34 5678", suffix: "567"))
        XCTAssertFalse(WhatsAppConversationPolicy.matchesPhoneSuffix(in: "+212 6 12 34 5678", suffix: "ABCD"))
    }

    func testBackgroundOperationMustPreserveTheFrontmostApplication() {
        XCTAssertTrue(WhatsAppConversationPolicy.preservesFrontmostApplication(before: 100, after: 100))
        XCTAssertTrue(WhatsAppConversationPolicy.preservesFrontmostApplication(before: nil, after: nil))
        XCTAssertFalse(WhatsAppConversationPolicy.preservesFrontmostApplication(before: 100, after: 200))
        XCTAssertFalse(WhatsAppConversationPolicy.preservesFrontmostApplication(before: 100, after: nil))
    }

    func testPostActionVerificationRequiresNewVisibleEvidence() {
        XCTAssertTrue(WhatsAppConversationPolicy.hasNewVisibleOccurrence(beforeCount: 0, afterCount: 1))
        XCTAssertTrue(WhatsAppConversationPolicy.hasNewVisibleOccurrence(beforeCount: 2, afterCount: 3))
        XCTAssertFalse(WhatsAppConversationPolicy.hasNewVisibleOccurrence(beforeCount: 2, afterCount: 2))
        XCTAssertFalse(WhatsAppConversationPolicy.hasNewVisibleOccurrence(beforeCount: 3, afterCount: 2))
        XCTAssertFalse(WhatsAppConversationPolicy.hasNewVisibleOccurrence(beforeCount: -1, afterCount: 1))
    }

    func testAttachmentApprovalBindsExactFileAndCaption() {
        let now = Date(timeIntervalSince1970: 1_000)
        var approval = WhatsAppAttachmentApproval(
            approvalID: "call-2",
            recipient: "Taha Haddar",
            recipientPhoneSuffix: "1234",
            fileID: "opaque-file-7",
            caption: "Please review",
            now: now
        )

        XCTAssertFalse(approval.consume(approvalID: "call-2", recipient: "Taha Haddar", recipientPhoneSuffix: "9999", fileID: "opaque-file-7", caption: "Please review", now: now))
        XCTAssertFalse(approval.consume(approvalID: "call-2", recipient: "Taha Haddar", recipientPhoneSuffix: "1234", fileID: "opaque-file-8", caption: "Please review", now: now))
        XCTAssertFalse(approval.consume(approvalID: "call-2", recipient: "Taha Haddar", recipientPhoneSuffix: "1234", fileID: "opaque-file-7", caption: "Different caption", now: now))
        XCTAssertTrue(approval.consume(approvalID: "call-2", recipient: "Taha Haddar", recipientPhoneSuffix: "1234", fileID: "opaque-file-7", caption: "Please review", now: now))
        XCTAssertFalse(approval.consume(approvalID: "call-2", recipient: "Taha Haddar", recipientPhoneSuffix: "1234", fileID: "opaque-file-7", caption: "Please review", now: now))
    }
}
