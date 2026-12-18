import Foundation

public enum TaskHistoryStatus: String, Codable, Sendable, Equatable {
    case planning
    case awaitingApproval
    case executing
    case succeeded
    case failed
    case cancelled
    case interrupted

    public init(agentState: AgentState) {
        switch agentState {
        case .idle, .planning: self = .planning
        case .awaitingApproval: self = .awaitingApproval
        case .executing: self = .executing
        case .succeeded: self = .succeeded
        case .failed: self = .failed
        case .cancelled: self = .cancelled
        }
    }

    public var isTerminal: Bool {
        self == .succeeded || self == .failed || self == .cancelled || self == .interrupted
    }
}

public struct TaskHistoryRecord: Codable, Sendable, Equatable, Identifiable {
    public let id: UUID
    public var title: String
    public var status: TaskHistoryStatus
    public let createdAt: Date
    public var updatedAt: Date
    /// nil means this record predates checkpoint safety metadata and must not be resumed.
    public var resumeSafety: Bool?

    public var canResumeFromStart: Bool { resumeSafety == true && status == .interrupted }

    public init(
        id: UUID,
        title: String,
        status: TaskHistoryStatus = .planning,
        createdAt: Date = .now,
        updatedAt: Date = .now,
        resumeSafety: Bool? = true
    ) {
        self.id = id
        self.title = String(title.prefix(120))
        self.status = status
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.resumeSafety = resumeSafety
    }
}
