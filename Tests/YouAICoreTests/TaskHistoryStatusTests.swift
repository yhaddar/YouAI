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

    func testRecordCapsTaskTitle() {
        let record = TaskHistoryRecord(id: UUID(), title: String(repeating: "x", count: 200))
        XCTAssertEqual(record.title.count, 120)
    }
}
