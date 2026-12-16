import XCTest
@testable import YouAICore

final class ActionPolicyTests: XCTestCase {
    func testReadOnlyActionCanRunWithoutApproval() {
        let proposal = ActionProposal(
            toolID: "files.list",
            summary: "List a user-selected folder",
            risk: .readOnly
        )

        XCTAssertEqual(ActionPolicy.decision(for: proposal), .allowed)
    }

    func testExplicitlyGatedReadOnlyActionRequiresApproval() {
        let proposal = ActionProposal(
            toolID: "browser.inspect",
            summary: "Inspect a sensitive page",
            risk: .readOnly,
            requiresExplicitApproval: true
        )

        XCTAssertEqual(ActionPolicy.decision(for: proposal), .approvalRequired)
    }

    func testLocalMutationRequiresApproval() {
        let proposal = ActionProposal(
            toolID: "files.rename",
            summary: "Rename a file",
            risk: .localMutation
        )

        XCTAssertEqual(ActionPolicy.decision(for: proposal), .approvalRequired)
    }

    func testExternalSideEffectRequiresApproval() {
        let proposal = ActionProposal(
            toolID: "whatsapp.send",
            summary: "Send a PDF to a contact",
            risk: .externalSideEffect
        )

        XCTAssertEqual(ActionPolicy.decision(for: proposal), .approvalRequired)
    }

    func testDestructiveActionRequiresApproval() {
        let proposal = ActionProposal(
            toolID: "files.delete",
            summary: "Delete a file",
            risk: .destructive
        )

        XCTAssertEqual(ActionPolicy.decision(for: proposal), .approvalRequired)
    }
}
