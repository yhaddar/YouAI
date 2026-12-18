import Foundation

/// The visual state of the YouAI robot-cat mascot.
///
/// The host application owns this value and passes changes into
/// `AssistantMascot`; the mascot never mutates its own state.
public enum AssistantState: String, CaseIterable, Equatable, Sendable {
    case idle
    case listening
    case thinking
    case searching
    case working
    case speaking
    case notifying
    case waiting
    case done
    case error

    /// A concise, user-facing accessibility description.
    public var accessibilityDescription: String {
        switch self {
        case .idle: "idle"
        case .listening: "listening"
        case .thinking: "thinking"
        case .searching: "searching the web and files"
        case .working: "working"
        case .speaking: "speaking"
        case .notifying: "announcing a notification"
        case .waiting: "waiting for approval"
        case .done: "finished"
        case .error: "error"
        }
    }

    /// Whether the state uses a repeating animation timeline.
    internal var hasRepeatingMotion: Bool {
        switch self {
        case .idle, .listening, .thinking, .searching, .working, .speaking, .notifying, .waiting:
            true
        case .done, .error:
            false
        }
    }
}
