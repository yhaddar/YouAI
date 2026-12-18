import Foundation

public struct QueuedTask: Identifiable, Codable, Sendable, Equatable {
    public let id: UUID
    public let prompt: String
    public let enqueuedAt: Date

    public init(id: UUID = UUID(), prompt: String, enqueuedAt: Date = .now) {
        self.id = id
        self.prompt = prompt
        self.enqueuedAt = enqueuedAt
    }
}

/// A bounded FIFO queue. It stores user prompts only; execution state and tool
/// calls are never persisted or replayed by this type.
public struct TaskQueue: Sendable {
    public static let maximumPromptLength = 20_000
    public let capacity: Int
    public private(set) var items: [QueuedTask] = []

    public init(capacity: Int = 5, items: [QueuedTask] = []) {
        self.capacity = max(1, capacity)
        self.items = Array(items.filter {
            let prompt = $0.prompt.trimmingCharacters(in: .whitespacesAndNewlines)
            return !prompt.isEmpty && prompt.count <= Self.maximumPromptLength
        }.prefix(self.capacity))
    }

    @discardableResult
    public mutating func enqueue(_ prompt: String) -> QueuedTask? {
        let normalized = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty, normalized.count <= Self.maximumPromptLength, items.count < capacity else { return nil }
        let task = QueuedTask(prompt: normalized)
        items.append(task)
        return task
    }

    public mutating func dequeue() -> QueuedTask? {
        guard !items.isEmpty else { return nil }
        return items.removeFirst()
    }

    public mutating func remove(id: UUID) {
        items.removeAll { $0.id == id }
    }

    public mutating func clear() {
        items.removeAll()
    }
}
