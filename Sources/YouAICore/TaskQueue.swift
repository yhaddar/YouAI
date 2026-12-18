import Foundation

public struct QueuedTask: Identifiable, Codable, Sendable, Equatable {
    public let id: UUID
    public let prompt: String
    public let enqueuedAt: Date
    public var isPaused: Bool

    public init(id: UUID = UUID(), prompt: String, enqueuedAt: Date = .now, isPaused: Bool = false) {
        self.id = id
        self.prompt = prompt
        self.enqueuedAt = enqueuedAt
        self.isPaused = isPaused
    }

    private enum CodingKeys: String, CodingKey {
        case id, prompt, enqueuedAt, isPaused
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        prompt = try container.decode(String.self, forKey: .prompt)
        enqueuedAt = try container.decodeIfPresent(Date.self, forKey: .enqueuedAt) ?? .now
        isPaused = try container.decodeIfPresent(Bool.self, forKey: .isPaused) ?? false
    }
}

/// A bounded FIFO queue of user prompts with per-item pause state. Tool-call
/// execution state and external side effects are never stored or replayed here.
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
        dequeueNextRunnable()
    }

    /// Dequeues the earliest runnable task, preserving FIFO order among unpaused items.
    public mutating func dequeueNextRunnable() -> QueuedTask? {
        guard let index = items.firstIndex(where: { !$0.isPaused }) else { return nil }
        return items.remove(at: index)
    }

    @discardableResult
    public mutating func pause(id: UUID) -> Bool {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return false }
        items[index].isPaused = true
        return true
    }

    @discardableResult
    public mutating func resume(id: UUID) -> Bool {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return false }
        items[index].isPaused = false
        return true
    }

    public mutating func remove(id: UUID) {
        items.removeAll { $0.id == id }
    }

    public mutating func clear() {
        items.removeAll()
    }
}
