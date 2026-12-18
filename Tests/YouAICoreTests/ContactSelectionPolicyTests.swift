import XCTest
@testable import YouAICore

final class ContactSelectionPolicyTests: XCTestCase {
    func testDuplicateNamesRequireAnExplicitContactAndPhoneSelection() {
        let candidates = [
            ContactSelectionCandidate(contactID: "c1", name: "Taha Haddar", phoneIndex: 0, phoneLabel: "Mobile", lastFourDigits: "1234"),
            ContactSelectionCandidate(contactID: "c2", name: "Taha Haddar", phoneIndex: 0, phoneLabel: "Mobile", lastFourDigits: "5678")
        ]
        XCTAssertTrue(ContactSelectionPolicy.requiresExplicitSelection(candidates))
        XCTAssertNil(ContactSelectionPolicy.selected(contactID: nil, phoneIndex: nil, from: candidates))
    }

    func testDuplicateNumbersAcrossDifferentNamesRequireExplicitSelection() {
        let candidates = [
            ContactSelectionCandidate(contactID: "c1", name: "Taha Work", phoneIndex: 0, phoneLabel: "Mobile", lastFourDigits: "1234"),
            ContactSelectionCandidate(contactID: "c2", name: "Taha Personal", phoneIndex: 0, phoneLabel: "Home", lastFourDigits: "1234")
        ]
        XCTAssertTrue(ContactSelectionPolicy.requiresExplicitSelection(candidates))
        XCTAssertEqual(ContactSelectionPolicy.selected(contactID: "c2", phoneIndex: 0, from: candidates)?.name, "Taha Personal")
    }

    func testSelectionRequiresExactlyOneMatchingContactAndPhoneIndex() {
        let candidates = [
            ContactSelectionCandidate(contactID: "c1", name: "Taha", phoneIndex: 0, phoneLabel: "Mobile", lastFourDigits: "1234"),
            ContactSelectionCandidate(contactID: "c1", name: "Taha", phoneIndex: 1, phoneLabel: "Home", lastFourDigits: "5678")
        ]
        XCTAssertEqual(ContactSelectionPolicy.selected(contactID: "c1", phoneIndex: 1, from: candidates)?.lastFourDigits, "5678")
        XCTAssertNil(ContactSelectionPolicy.selected(contactID: "c1", phoneIndex: nil, from: candidates))
        XCTAssertNil(ContactSelectionPolicy.selected(contactID: "missing", phoneIndex: 0, from: candidates))
    }

    func testSelectedContactNumberMustMatchTheOriginalFullNumberFingerprint() {
        let candidate = ContactSelectionCandidate(
            contactID: "c1",
            name: "Taha",
            phoneIndex: 0,
            phoneFingerprint: "full-number-hash-a",
            phoneLabel: "Mobile",
            lastFourDigits: "1234"
        )
        XCTAssertTrue(ContactSelectionPolicy.matchesCurrentNumber(candidate: candidate, currentFingerprint: "full-number-hash-a"))
        XCTAssertFalse(ContactSelectionPolicy.matchesCurrentNumber(candidate: candidate, currentFingerprint: "full-number-hash-b"))
        XCTAssertFalse(ContactSelectionPolicy.matchesCurrentNumber(candidate: candidate, currentFingerprint: nil))
    }

    func testDuplicateIdenticalSelectionTokensFailClosed() {
        let candidate = ContactSelectionCandidate(contactID: "c1", name: "Taha", phoneIndex: 0, phoneLabel: "Mobile", lastFourDigits: "1234")
        XCTAssertNil(ContactSelectionPolicy.selected(contactID: "c1", phoneIndex: 0, from: [candidate, candidate]))
    }
}
