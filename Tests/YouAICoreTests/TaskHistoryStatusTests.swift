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

    func testRecordCapsTaskTitle() {
        let record = TaskHistoryRecord(id: UUID(), title: String(repeating: "x", count: 200))
        XCTAssertEqual(record.title.count, 120)
    }
}
