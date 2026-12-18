import XCTest
@testable import YouAICore

final class TaskQueueTests: XCTestCase {
    func testQueuePreservesFIFOOrder() {
        var queue = TaskQueue(capacity: 3)
        XCTAssertNotNil(queue.enqueue("first"))
        XCTAssertNotNil(queue.enqueue("second"))
        XCTAssertNotNil(queue.enqueue("third"))

        XCTAssertEqual(queue.dequeue()?.prompt, "first")
        XCTAssertEqual(queue.dequeue()?.prompt, "second")
        XCTAssertEqual(queue.dequeue()?.prompt, "third")
        XCTAssertNil(queue.dequeue())
    }

    func testQueueRejectsBlankPromptsAndEnforcesCapacity() {
        var queue = TaskQueue(capacity: 2)
        XCTAssertNil(queue.enqueue("  \n"))
        XCTAssertNotNil(queue.enqueue("one"))
        XCTAssertNotNil(queue.enqueue("two"))
        XCTAssertNil(queue.enqueue("three"))
        XCTAssertEqual(queue.items.count, 2)
    }

    func testQueueCanRemoveAndClearPendingTasks() {
        var queue = TaskQueue(capacity: 3)
        let first = queue.enqueue("first")
        _ = queue.enqueue("second")
        XCTAssertNotNil(first)

        queue.remove(id: first!.id)
        XCTAssertEqual(queue.items.map(\.prompt), ["second"])
        queue.clear()
        XCTAssertTrue(queue.items.isEmpty)
    }
}
