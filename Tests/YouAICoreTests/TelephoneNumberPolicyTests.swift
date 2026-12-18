import XCTest
@testable import YouAICore

final class TelephoneNumberPolicyTests: XCTestCase {
    func testNormalizesMoroccanInternationalNumber() {
        XCTAssertEqual(
            TelephoneNumberPolicy.normalize("+212 6 12-34-56-78"),
            "+212612345678"
        )
    }

    func testNormalizesLocalNumberWithoutGuessingCountryCode() {
        XCTAssertEqual(
            TelephoneNumberPolicy.normalize("06 (12) 34.56/78"),
            "0612345678"
        )
    }

    func testRejectsNumbersThatAreTooShort() {
        XCTAssertNil(TelephoneNumberPolicy.normalize("12345"))
    }

    func testRejectsMisplacedPlusSign() {
        XCTAssertNil(TelephoneNumberPolicy.normalize("06+12345678"))
    }

    func testRejectsExtensionsAndAlphabeticCharacters() {
        XCTAssertNil(TelephoneNumberPolicy.normalize("+212612345678 ext 2"))
    }

    func testRejectsNonASCIIDigits() {
        XCTAssertNil(TelephoneNumberPolicy.normalize("٠٦١٢٣٤٥٦٧٨"))
    }
}
