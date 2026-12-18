import XCTest
@testable import YouAICore

final class TaskIdempotencyPolicyTests: XCTestCase {
    func testNewPreparedOrAwaitingApprovalStepsMayBeReserved() {
        XCTAssertTrue(TaskIdempotencyPolicy.mayBegin(existingPhase: nil))
        XCTAssertTrue(TaskIdempotencyPolicy.mayBegin(existingPhase: .prepared))
        XCTAssertTrue(TaskIdempotencyPolicy.mayBegin(existingPhase: .awaitingApproval))
    }

    func testExecutingOrTerminalSideEffectStepsCannotBeReplayed() {
        for phase in [TaskStepPhase.executing, .completed, .failed, .uncertain, .cancelled] {
            XCTAssertFalse(TaskIdempotencyPolicy.mayBegin(existingPhase: phase), "Unexpected replay permission for \(phase)")
        }
    }
}
