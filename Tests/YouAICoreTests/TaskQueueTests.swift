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

    func testQueueTrimsPromptAndClampsCapacityToAtLeastOne() {
        var queue = TaskQueue(capacity: 0)
        XCTAssertEqual(queue.capacity, 1)
        let queued = queue.enqueue("  do the task  ")
        XCTAssertEqual(queued?.prompt, "do the task")
        XCTAssertEqual(queue.items.count, 1)
        XCTAssertNil(queue.enqueue("another task"))
    }

    func testPausedQueueItemsAreSkippedUntilResumed() {
        var queue = TaskQueue(capacity: 4)
        let first = queue.enqueue("first")!
        _ = queue.enqueue("second")
        XCTAssertTrue(queue.pause(id: first.id))

        XCTAssertEqual(queue.dequeueNextRunnable()?.prompt, "second")
        XCTAssertNil(queue.dequeueNextRunnable())
        XCTAssertTrue(queue.resume(id: first.id))
        XCTAssertEqual(queue.dequeueNextRunnable()?.prompt, "first")
    }

    func testQueueCanRemoveAndClearPendingTasks() {
        var queue = TaskQueue(capacity: 3)
        let first = queue.enqueue("first")
        _ = queue.enqueue("second")
        guard let first else {
            XCTFail("Expected first task to be enqueued")
            return
        }

        queue.remove(id: first.id)
        XCTAssertEqual(queue.items.map(\.prompt), ["second"])
        queue.remove(id: UUID())
        XCTAssertEqual(queue.items.map(\.prompt), ["second"])
        queue.clear()
        XCTAssertTrue(queue.items.isEmpty)
    }
}
