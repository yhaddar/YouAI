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
    /// Only explicitly listed transitions are accepted. Starting a new task
    /// from a terminal state is allowed; terminal states cannot resume themselves.
    public static func transition(from current: AgentState, to next: AgentState) throws {
        let allowed: Bool
        switch (current, next) {
        case (.idle, .planning),
             (.planning, .awaitingApproval),
             (.planning, .executing),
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
