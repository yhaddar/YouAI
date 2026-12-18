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

    func testQueueRestoresPersistedItemsInOrderAndKeepsIDs() {
        let first = QueuedTask(id: UUID(), prompt: "first")
        let second = QueuedTask(id: UUID(), prompt: "second")
        let queue = TaskQueue(capacity: 5, items: [first, second])
        XCTAssertEqual(queue.items, [first, second])
        XCTAssertEqual(queue.items.first?.id, first.id)
    }

    func testQueueRestoreRemainsBoundedAndDropsBlankPrompts() {
        let items = [
            QueuedTask(prompt: "one"),
            QueuedTask(prompt: "   "),
            QueuedTask(prompt: "two"),
            QueuedTask(prompt: "three")
        ]
        let queue = TaskQueue(capacity: 2, items: items)
        XCTAssertEqual(queue.items.map(\.prompt), ["one", "two"])
    }

    func testQueueRejectsPromptsLongerThanThePersistenceLimit() {
        var queue = TaskQueue(capacity: 5)
        XCTAssertNil(queue.enqueue(String(repeating: "x", count: TaskQueue.maximumPromptLength + 1)))
        XCTAssertNotNil(queue.enqueue(String(repeating: "x", count: TaskQueue.maximumPromptLength)))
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
