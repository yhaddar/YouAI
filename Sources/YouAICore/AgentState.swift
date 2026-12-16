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
        case .succeeded, .failed, .cancelled:
            return true
        case .idle, .planning, .awaitingApproval, .executing:
            return false
        }
    }
}
