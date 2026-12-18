import XCTest
@testable import YouAICore

final class ActionPolicyTests: XCTestCase {
    func testReadOnlyActionCanRunWithoutApproval() {
        let proposal = ActionProposal(toolID: "files.list", summary: "List a user-selected folder", risk: .readOnly)
        XCTAssertEqual(ActionPolicy.decision(for: proposal), .allowed)
    }

    func testExplicitlyGatedReadOnlyActionRequiresApproval() {
        let proposal = ActionProposal(toolID: "browser.inspect", summary: "Inspect a sensitive page", risk: .readOnly, requiresExplicitApproval: true)
        XCTAssertEqual(ActionPolicy.decision(for: proposal), .approvalRequired)
    }

    func testRoutineLocalMutationRunsAutomatically() {
        let proposal = ActionProposal(toolID: "app.navigate", summary: "Navigate within an app", risk: .localMutation)
        XCTAssertEqual(ActionPolicy.decision(for: proposal), .allowed)
    }

    func testExplicitlyGatedLocalMutationRequiresApproval() {
        let proposal = ActionProposal(toolID: "files.rename", summary: "Rename a file", risk: .localMutation, requiresExplicitApproval: true)
        XCTAssertEqual(ActionPolicy.decision(for: proposal), .approvalRequired)
    }

    func testExternalSideEffectRequiresApproval() {
        let proposal = ActionProposal(toolID: "whatsapp.send", summary: "Send a PDF to a contact", risk: .externalSideEffect)
        XCTAssertEqual(ActionPolicy.decision(for: proposal), .approvalRequired)
    }

    func testDestructiveActionRequiresApproval() {
        let proposal = ActionProposal(toolID: "files.delete", summary: "Delete a file", risk: .destructive)
        XCTAssertEqual(ActionPolicy.decision(for: proposal), .approvalRequired)
    }
}

final class AgentStateMachineTests: XCTestCase {
    func testNormalChatResponseCanCompleteFromPlanning() throws {
        XCTAssertNoThrow(try AgentStateMachine.transition(from: .idle, to: .planning))
        XCTAssertNoThrow(try AgentStateMachine.transition(from: .planning, to: .succeeded))
    }

    func testNormalApprovalExecutionLifecycle() throws {
        XCTAssertNoThrow(try AgentStateMachine.transition(from: .idle, to: .planning))
        XCTAssertNoThrow(try AgentStateMachine.transition(from: .planning, to: .awaitingApproval))
        XCTAssertNoThrow(try AgentStateMachine.transition(from: .awaitingApproval, to: .executing))
        XCTAssertNoThrow(try AgentStateMachine.transition(from: .executing, to: .planning))
        XCTAssertNoThrow(try AgentStateMachine.transition(from: .planning, to: .succeeded))
    }

    func testPlanningCanFailOrBeCancelled() {
        XCTAssertNoThrow(try AgentStateMachine.transition(from: .planning, to: .failed))
        XCTAssertNoThrow(try AgentStateMachine.transition(from: .planning, to: .cancelled))
    }

    func testTerminalStateCanOnlyStartANewTask() {
        XCTAssertNoThrow(try AgentStateMachine.transition(from: .succeeded, to: .planning))
        XCTAssertThrowsError(try AgentStateMachine.transition(from: .succeeded, to: .executing))
    }

    func testCannotSkipPlanningOrApproval() {
        XCTAssertThrowsError(try AgentStateMachine.transition(from: .idle, to: .executing))
        XCTAssertThrowsError(try AgentStateMachine.transition(from: .idle, to: .succeeded))
        XCTAssertThrowsError(try AgentStateMachine.transition(from: .awaitingApproval, to: .succeeded))
    }
}

final class FileScopePolicyTests: XCTestCase {
    func testAllowsDescendantFile() {
        let root = URL(fileURLWithPath: "/Users/test/Documents")
        let file = URL(fileURLWithPath: "/Users/test/Documents/report.pdf")
        XCTAssertTrue(FileScopePolicy.isWithinAuthorizedRoot(candidate: file, root: root))
    }

    func testRejectsRootItself() {
        let root = URL(fileURLWithPath: "/Users/test/Documents")
        XCTAssertFalse(FileScopePolicy.isWithinAuthorizedRoot(candidate: root, root: root))
    }

    func testRejectsSiblingWithSharedPrefix() {
        let root = URL(fileURLWithPath: "/Users/test/Documents")
        let sibling = URL(fileURLWithPath: "/Users/test/Documents-Private/secret.pdf")
        XCTAssertFalse(FileScopePolicy.isWithinAuthorizedRoot(candidate: sibling, root: root))
    }

    func testRejectsParentDirectory() {
        let root = URL(fileURLWithPath: "/Users/test/Documents")
        let parent = URL(fileURLWithPath: "/Users/test")
        XCTAssertFalse(FileScopePolicy.isWithinAuthorizedRoot(candidate: parent, root: root))
    }
}

extension FileScopePolicyTests {
    func testRejectsSymlinkThatEscapesAuthorizedFolder() throws {
        let base = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let root = base.appendingPathComponent("allowed", isDirectory: true)
        let outside = base.appendingPathComponent("private", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outside, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: base) }

        let secret = outside.appendingPathComponent("secret.pdf")
        try Data("private".utf8).write(to: secret)
        let escapeLink = root.appendingPathComponent("shortcut.pdf")
        try FileManager.default.createSymbolicLink(at: escapeLink, withDestinationURL: secret)

        XCTAssertFalse(FileScopePolicy.isWithinAuthorizedRoot(candidate: escapeLink, root: root))
    }
}

final class EndpointTransportPolicyTests: XCTestCase {
    func testAllowsLocalFreeLLMAPIHTTP() {
        XCTAssertTrue(EndpointTransportPolicy.allows(URL(string: "http://127.0.0.1:31415/v1/chat/completions")!))
    }

    func testRejectsRemoteHTTP() {
        XCTAssertFalse(EndpointTransportPolicy.allows(URL(string: "http://api.example.com/v1/chat/completions")!))
    }

    func testAllowsRemoteHTTPS() {
        XCTAssertTrue(EndpointTransportPolicy.allows(URL(string: "https://api.example.com/v1/chat/completions")!))
    }

    func testRejectsCredentialsEmbeddedInURL() {
        XCTAssertFalse(EndpointTransportPolicy.allows(URL(string: "https://user:secret@api.example.com/v1")!))
    }
}


final class SendControlPolicyTests: XCTestCase {
    func testBlocksEnglishSendAndSubmitLabels() {
        XCTAssertTrue(SendControlPolicy.isSendControlLabel("Send"))
        XCTAssertTrue(SendControlPolicy.isSendControlLabel("Send message"))
        XCTAssertTrue(SendControlPolicy.isSendControlLabel("Submit"))
        XCTAssertTrue(SendControlPolicy.isSendControlLabel("Resend"))
    }

    func testBlocksFrenchAndArabicSendLabels() {
        XCTAssertTrue(SendControlPolicy.isSendControlLabel("Envoyer"))
        XCTAssertTrue(SendControlPolicy.isSendControlLabel("Envoyer le message"))
        XCTAssertTrue(SendControlPolicy.isSendControlLabel("إرسال"))
        XCTAssertTrue(SendControlPolicy.isSendControlLabel("ارسال"))
    }

    func testAllowsOrdinaryControls() {
        XCTAssertFalse(SendControlPolicy.isSendControlLabel("Search"))
        XCTAssertFalse(SendControlPolicy.isSendControlLabel("Open file"))
        XCTAssertFalse(SendControlPolicy.isSendControlLabel("Open settings"))
        XCTAssertFalse(SendControlPolicy.isSendControlLabel("Phone number"))
        XCTAssertFalse(SendControlPolicy.isSendControlLabel("Postcode"))
    }

    func testBlocksOtherExternalSideEffectControls() {
        for label in ["Call", "Forward", "Share", "Publish", "Pay", "Book", "Reserve", "Confirm", "Subscribe", "Appeler", "Confirmer", "Partager", "Transférer", "Téléphoner", "Réserver", "Attach file", "Upload", "Upload file", "Joindre", "Attacher", "Téléverser", "إرفاق", "رفع", "اتصال"] {
            XCTAssertTrue(SendControlPolicy.isSendControlLabel(label), label)
        }
    }

    func testDetectsPasteControls() {
        for label in ["Paste", "Paste item", "Coller", "لصق"] {
            XCTAssertTrue(SendControlPolicy.isPasteControlLabel(label), label)
        }
        XCTAssertFalse(SendControlPolicy.isPasteControlLabel("Pasteboard"))
    }

    func testRecognizesDestructiveControls() {
        XCTAssertTrue(SendControlPolicy.isDestructiveControlLabel("Delete"))
        XCTAssertTrue(SendControlPolicy.isDestructiveControlLabel("Remove account"))
        XCTAssertTrue(SendControlPolicy.isDestructiveControlLabel("Supprimer le compte"))
        XCTAssertTrue(SendControlPolicy.isDestructiveControlLabel("Désinstaller"))
        XCTAssertTrue(SendControlPolicy.isDestructiveControlLabel("Réinitialiser"))
        XCTAssertTrue(SendControlPolicy.isDestructiveControlLabel("حذف"))
        XCTAssertFalse(SendControlPolicy.isDestructiveControlLabel("Search"))
        XCTAssertFalse(SendControlPolicy.isDestructiveControlLabel("Open settings"))
    }
}


final class WhatsAppInteractionPolicyTests: XCTestCase {
    func testAllowsSelectingConversationRowsAndCells() {
        XCTAssertFalse(WhatsAppInteractionPolicy.shouldBlockClick(isWhatsAppContext: true, role: "AXRow", label: "Taha"))
        XCTAssertFalse(WhatsAppInteractionPolicy.shouldBlockClick(isWhatsAppContext: true, role: "AXCell", label: "Family"))
        XCTAssertFalse(WhatsAppInteractionPolicy.shouldBlockClick(isWhatsAppContext: true, role: "AXOutlineRow", label: "Taha"))
    }

    func testAllowsOnlyKnownNavigationButtons() {
        XCTAssertFalse(WhatsAppInteractionPolicy.shouldBlockClick(isWhatsAppContext: true, role: "AXButton", label: "Chats"))
        XCTAssertFalse(WhatsAppInteractionPolicy.shouldBlockClick(isWhatsAppContext: true, role: "AXButton", label: "New chat"))
        XCTAssertFalse(WhatsAppInteractionPolicy.shouldBlockClick(isWhatsAppContext: true, role: "AXButton", label: "Rechercher"))
    }

    func testBlocksUnknownAndIconOnlyWhatsAppButtons() {
        XCTAssertTrue(WhatsAppInteractionPolicy.shouldBlockClick(isWhatsAppContext: true, role: "AXButton", label: "More options"))
        XCTAssertTrue(WhatsAppInteractionPolicy.shouldBlockClick(isWhatsAppContext: true, role: "AXButton", label: ""))
        XCTAssertTrue(WhatsAppInteractionPolicy.shouldBlockClick(isWhatsAppContext: true, role: "AXMenuItem", label: "Open"))
    }

    func testBlocksSendPasteAndAttachmentControlsInWhatsApp() {
        for label in ["Send", "Send message", "Paste", "Attach", "Upload", "Open", "Choose", "Select", "Envoyer", "إرسال"] {
            XCTAssertTrue(WhatsAppInteractionPolicy.shouldBlockClick(isWhatsAppContext: true, role: "AXButton", label: label), label)
        }
    }

    func testDoesNotApplyWhatsAppNavigationRestrictionToOtherApps() {
        XCTAssertFalse(WhatsAppInteractionPolicy.shouldBlockClick(isWhatsAppContext: false, role: "AXButton", label: "Save"))
        XCTAssertTrue(WhatsAppInteractionPolicy.shouldBlockClick(isWhatsAppContext: false, role: "AXButton", label: "Send"))
    }
}
