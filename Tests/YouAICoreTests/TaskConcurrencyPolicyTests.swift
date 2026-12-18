import XCTest
@testable import YouAICore

final class TaskConcurrencyPolicyTests: XCTestCase {
    func testReadOnlyWorkerCapacityIsBounded() {
        XCTAssertTrue(TaskConcurrencyPolicy.canStartReadOnlyTask(activeCount: 0))
        XCTAssertTrue(TaskConcurrencyPolicy.canStartReadOnlyTask(activeCount: 1))
        XCTAssertFalse(TaskConcurrencyPolicy.canStartReadOnlyTask(activeCount: 2))
        XCTAssertFalse(TaskConcurrencyPolicy.canStartReadOnlyTask(activeCount: -1))
    }

    func testConcurrentWorkersOnlyReceiveReadOnlyTools() {
        XCTAssertTrue(TaskConcurrencyPolicy.allowsReadOnlyTool("search_files"))
        XCTAssertTrue(TaskConcurrencyPolicy.allowsReadOnlyTool("find_installed_applications"))
        XCTAssertTrue(TaskConcurrencyPolicy.allowsReadOnlyTool("list_running_applications"))
        XCTAssertTrue(TaskConcurrencyPolicy.allowsReadOnlyTool("inspect_running_app"))
        XCTAssertFalse(TaskConcurrencyPolicy.allowsReadOnlyTool("prepare_whatsapp_message"))
        XCTAssertFalse(TaskConcurrencyPolicy.allowsReadOnlyTool("place_call"))
        XCTAssertFalse(TaskConcurrencyPolicy.allowsReadOnlyTool("read_file_text"))
    }
}
