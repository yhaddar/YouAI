import Foundation

public enum AgentState: String, Codable, Sendable, Equatable {
    case idle
    case planning
    case awaitingApproval
    case executing
    case succeeded
    case failed
    case cancelled

    public var isTerminal: Bool {
        switch self {
        case .succeeded, .failed, .cancelled: return true
        case .idle, .planning, .awaitingApproval, .executing: return false
        }
    }
}

public enum AgentStateTransitionError: Error, Equatable {
    case invalidTransition(from: AgentState, to: AgentState)
}

public enum AgentStateMachine {
    /// Only explicitly listed transitions are accepted. A normal assistant
    /// response can complete directly from planning; tool execution follows
    /// the approval/execution path. A terminal state may start a new task.
    public static func transition(from current: AgentState, to next: AgentState) throws {
        let allowed: Bool
        switch (current, next) {
        case (.idle, .planning),
             (.planning, .awaitingApproval),
             (.planning, .executing),
             (.planning, .succeeded),
             (.planning, .failed),
             (.planning, .cancelled),
             (.awaitingApproval, .executing),
             (.awaitingApproval, .planning),
             (.awaitingApproval, .cancelled),
             (.executing, .planning),
             (.executing, .succeeded),
             (.executing, .failed),
             (.executing, .cancelled),
             (.succeeded, .planning),
             (.failed, .planning),
             (.cancelled, .planning):
            allowed = true
        default:
            allowed = false
        }
        guard allowed else {
            throw AgentStateTransitionError.invalidTransition(from: current, to: next)
        }
    }
}
