import Foundation

public enum ActionRisk: String, Codable, Sendable, Equatable {
    case readOnly
    case localMutation
    case externalSideEffect
    case destructive
}

public struct ActionProposal: Codable, Sendable, Equatable {
    public let id: UUID
    public let toolID: String
    public let summary: String
    public let risk: ActionRisk
    public let requiresExplicitApproval: Bool

    public init(
        id: UUID = UUID(),
        toolID: String,
        summary: String,
        risk: ActionRisk,
        requiresExplicitApproval: Bool = false
    ) {
        self.id = id
        self.toolID = toolID
        self.summary = summary
        self.risk = risk
        self.requiresExplicitApproval = requiresExplicitApproval
    }
}

public enum ApprovalDecision: Sendable, Equatable {
    case allowed
    case approvalRequired
}

public enum ActionPolicy {
    /// Fail-closed policy: external, destructive and explicitly gated actions
    /// always require a fresh user confirmation.
    public static func decision(for proposal: ActionProposal) -> ApprovalDecision {
        switch proposal.risk {
        case .readOnly:
            return proposal.requiresExplicitApproval ? .approvalRequired : .allowed
        case .localMutation, .externalSideEffect, .destructive:
            return .approvalRequired
        }
    }
}


public enum SendControlPolicy {
    private static let indicators = ["send", "envoyer", "submit", "إرسال", "ارسال"]

    /// Generic accessibility clicks must never activate likely message/form submission controls.
    /// A dedicated workflow must display the exact recipient and payload before enabling send.
    public static func isSendControlLabel(_ label: String) -> Bool {
        let normalized = label
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .lowercased()
        return indicators.contains { normalized.contains($0) }
    }
}
