import XCTest
@testable import YouAICore

final class TaskHistoryStatusTests: XCTestCase {
    func testMapsAgentLifecycleStates() {
        XCTAssertEqual(TaskHistoryStatus(agentState: .awaitingApproval), .awaitingApproval)
        XCTAssertEqual(TaskHistoryStatus(agentState: .executing), .executing)
        XCTAssertEqual(TaskHistoryStatus(agentState: .succeeded), .succeeded)
        XCTAssertEqual(TaskHistoryStatus(agentState: .failed), .failed)
        XCTAssertEqual(TaskHistoryStatus(agentState: .cancelled), .cancelled)
    }

    func testOnlyTerminalStatesAreTerminal() {
        XCTAssertFalse(TaskHistoryStatus.planning.isTerminal)
        XCTAssertFalse(TaskHistoryStatus.awaitingApproval.isTerminal)
        XCTAssertFalse(TaskHistoryStatus.executing.isTerminal)
        XCTAssertTrue(TaskHistoryStatus.succeeded.isTerminal)
        XCTAssertTrue(TaskHistoryStatus.interrupted.isTerminal)
    }

    func testResumeRequiresInterruptedStatusAndSafeCheckpoint() {
        let safeInterrupted = TaskHistoryRecord(id: UUID(), title: "Find a file", status: .interrupted, resumeSafety: true)
        let unsafeInterrupted = TaskHistoryRecord(id: UUID(), title: "Send a message", status: .interrupted, resumeSafety: false)
        let active = TaskHistoryRecord(id: UUID(), title: "Find a file", status: .planning, resumeSafety: true)

        XCTAssertTrue(safeInterrupted.canResumeFromStart)
        XCTAssertFalse(unsafeInterrupted.canResumeFromStart)
        XCTAssertFalse(active.canResumeFromStart)
    }

    func testEmptyResumePromptFallsBackToShortTitle() {
        let record = TaskHistoryRecord(
            id: UUID(),
            title: "Safe short task",
            status: .interrupted,
            resumeSafety: true,
            resumePrompt: ""
        )
        XCTAssertTrue(record.canResumeFromStart)
    }

    func testSafeResumeRetainsFullPromptBeyondShortTitle() {
        let prompt = String(repeating: "find and summarize files ", count: 25)
        let record = TaskHistoryRecord(
            id: UUID(),
            title: String(prompt.prefix(120)),
            status: .interrupted,
            resumeSafety: true,
            resumePrompt: prompt
        )
        XCTAssertTrue(record.canResumeFromStart)
        XCTAssertEqual(record.resumePrompt, prompt)
    }

    func testLegacyTaskRecordWithoutResumeMetadataCannotBeResumed() throws {
        let legacy = """
        {
          "id": "\(UUID().uuidString)",
          "title": "Legacy task",
          "status": "interrupted",
          "createdAt": 0,
          "updatedAt": 0
        }
        """.data(using: .utf8)!
        let record = try JSONDecoder().decode(TaskHistoryRecord.self, from: legacy)
        XCTAssertFalse(record.canResumeFromStart)
    }

    func testCheckpointJournalStoresOnlySafeActionMetadata() throws {
        let taskID = UUID()
        let checkpoint = TaskStepCheckpoint(
            sequence: 0,
            toolCallID: "call-1",
            action: "click_accessibility_element",
            phase: .executing
        )
        var record = TaskHistoryRecord(id: taskID, title: "Send a message", status: .interrupted, resumeSafety: false, checkpoints: [checkpoint])
        XCTAssertTrue(record.requiresManualReconciliation)
        XCTAssertFalse(record.canResumeFromStart)
        let encoded = try JSONEncoder().encode(record)
        let json = String(decoding: encoded, as: UTF8.self)
        XCTAssertTrue(json.contains("click_accessibility_element"))
        XCTAssertTrue(json.contains("schemaVersion"))
        XCTAssertEqual(checkpoint.schemaVersion, 1)
        XCTAssertFalse(json.contains("recipient"))
        XCTAssertFalse(json.contains("message body"))
        XCTAssertFalse(json.contains("/Users/"))
    }

    func testCompletedCheckpointIsNotAutomaticallyResumed() {
        let checkpoint = TaskStepCheckpoint(sequence: 0, toolCallID: "call-1", action: "open_file", phase: .completed)
        let record = TaskHistoryRecord(id: UUID(), title: "Open a file", status: .interrupted, resumeSafety: false, checkpoints: [checkpoint])
        XCTAssertFalse(record.canResumeFromStart)
        XCTAssertFalse(record.requiresManualReconciliation)
    }

    func testLegacyRecordWithoutCheckpointsRemainsDecodable() throws {
        let legacy = """
        {"id":"\(UUID().uuidString)","title":"Old task","status":"interrupted","createdAt":0,"updatedAt":0}
        """.data(using: .utf8)!
        let record = try JSONDecoder().decode(TaskHistoryRecord.self, from: legacy)
        XCTAssertNil(record.checkpoints)
        XCTAssertFalse(record.canResumeFromStart)
    }

    func testPreparedSideEffectIntentRequiresManualReconciliation() {
        let checkpoint = TaskStepCheckpoint(
            sequence: 0,
            toolCallID: "call-1",
            action: "prepare_whatsapp_message",
            idempotencyDigest: String(repeating: "b", count: 64),
            phase: .prepared
        )
        let record = TaskHistoryRecord(
            id: UUID(),
            title: "Send a WhatsApp message",
            status: .interrupted,
            resumeSafety: true,
            checkpoints: [checkpoint]
        )
        XCTAssertFalse(record.canResumeFromStart)
        XCTAssertTrue(record.requiresManualReconciliation)
    }

    func testCheckpointIdempotencyDigestIsOptionalForLegacyAndRoundTrips() throws {
        let checkpoint = TaskStepCheckpoint(
            sequence: 0,
            toolCallID: "call-1",
            action: "prepare_whatsapp_message",
            idempotencyDigest: String(repeating: "a", count: 64),
            phase: .executing
        )
        let encoded = try JSONEncoder().encode(checkpoint)
        let decoded = try JSONDecoder().decode(TaskStepCheckpoint.self, from: encoded)
        XCTAssertEqual(decoded.idempotencyDigest, String(repeating: "a", count: 64))

        var legacyObject = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        legacyObject.removeValue(forKey: "idempotencyDigest")
        let legacyData = try JSONSerialization.data(withJSONObject: legacyObject)
        let legacyDecoded = try JSONDecoder().decode(TaskStepCheckpoint.self, from: legacyData)
        XCTAssertNil(legacyDecoded.idempotencyDigest)
    }

    func testPreparedOnlyCheckpointCanBeSafelyRestarted() {
        let prepared = TaskStepCheckpoint(sequence: 0, toolCallID: "call-1", action: "search_files", phase: .prepared)
        let record = TaskHistoryRecord(id: UUID(), title: "Find a file", status: .interrupted, resumeSafety: true, checkpoints: [prepared])
        XCTAssertTrue(record.canResumeFromStart)
        XCTAssertFalse(record.requiresManualReconciliation)
    }

    func testRecordCapsTaskTitle() {
        let record = TaskHistoryRecord(id: UUID(), title: String(repeating: "x", count: 200))
        XCTAssertEqual(record.title.count, 120)
    }
}
