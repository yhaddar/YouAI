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
    /// Full original prompt, encrypted at rest, retained only when it fits the bounded safe-resume limit.
    /// Optional for backwards compatibility with older encrypted history records.
    public var resumePrompt: String?
    /// Optional for backwards compatibility with encrypted history written by older releases.
    public var checkpoints: [TaskStepCheckpoint]?

    public var requiresManualReconciliation: Bool {
        status == .interrupted && (checkpoints ?? []).contains {
            (
                $0.phase == .executing
                    || $0.phase == .awaitingApproval
                    || $0.phase == .uncertain
                    || $0.phase == .failed
                    || ($0.phase == .prepared && $0.idempotencyDigest != nil)
            )
        }
    }

    private var hasSafeResumePrompt: Bool {
        guard let resumePrompt, !resumePrompt.isEmpty else { return title.count <= 120 }
        return resumePrompt.count <= 20_000
    }

    public var canResumeFromStart: Bool {
        resumeSafety == true && status == .interrupted
            && hasSafeResumePrompt
            && (checkpoints ?? []).allSatisfy { $0.phase == .prepared && $0.idempotencyDigest == nil }
    }

    public init(
        id: UUID,
        title: String,
        status: TaskHistoryStatus = .planning,
        createdAt: Date = .now,
        updatedAt: Date = .now,
        resumeSafety: Bool? = true,
        resumePrompt: String? = nil,
        checkpoints: [TaskStepCheckpoint]? = []
    ) {
        self.id = id
        self.title = String(title.prefix(120))
        self.status = status
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.resumeSafety = resumeSafety
        let boundedResumePrompt = resumePrompt.map { String($0.prefix(20_000)) }
        self.resumePrompt = boundedResumePrompt?.isEmpty == false ? boundedResumePrompt : nil
        self.checkpoints = checkpoints
    }
}

public enum TaskStepPhase: String, Codable, Sendable, Equatable {
    case prepared
    case awaitingApproval
    case executing
    case completed
    case failed
    case uncertain
    case cancelled
}

/// A privacy-minimal execution journal entry. It deliberately stores no tool arguments,
/// recipient, message body, file path, document content, or Accessibility element ID.
public struct TaskStepCheckpoint: Codable, Sendable, Equatable, Identifiable {
    public let id: UUID
    public let schemaVersion: Int
    public let sequence: Int
    public let toolCallID: String
    public let action: String
    public let idempotencyKey: UUID
    /// SHA-256 of task ID + canonical action intent; never stores raw arguments.
    /// Optional for backwards compatibility with older encrypted history.
    public var idempotencyDigest: String?
    public var phase: TaskStepPhase
    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        schemaVersion: Int = 1,
        sequence: Int,
        toolCallID: String,
        action: String,
        idempotencyKey: UUID = UUID(),
        idempotencyDigest: String? = nil,
        phase: TaskStepPhase,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.schemaVersion = max(1, schemaVersion)
        self.sequence = max(0, sequence)
        self.toolCallID = String(toolCallID.prefix(160))
        self.action = String(action.prefix(64))
        self.idempotencyKey = idempotencyKey
        self.idempotencyDigest = idempotencyDigest
        self.phase = phase
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
