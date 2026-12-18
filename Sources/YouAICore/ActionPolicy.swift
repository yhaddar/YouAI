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
    /// Routine local actions run automatically. Explicitly gated, external and
    /// destructive actions still require a fresh user confirmation.
    public static func decision(for proposal: ActionProposal) -> ApprovalDecision {
        switch proposal.risk {
        case .readOnly, .localMutation:
            return proposal.requiresExplicitApproval ? .approvalRequired : .allowed
        case .externalSideEffect, .destructive:
            return .approvalRequired
        }
    }
}


public enum SendControlPolicy {
    private static let indicators = [
        "send", "resend", "submit", "forward", "share", "publish", "post",
        "call", "dial", "buy", "purchase", "checkout", "pay", "order", "book", "reserve", "confirm", "subscribe",
        "envoyer", "transférer", "partager", "publier", "appeler", "téléphoner",
        "acheter", "commander", "payer", "réserver", "confirmer",
        "إرسال", "ارسال", "مشاركة", "نشر", "اتصال", "اتصل", "حجز", "تأكيد", "شراء", "دفع"
    ]

    /// Generic accessibility clicks must never activate likely message/form submission controls.
    /// A dedicated workflow must display the exact recipient and payload before enabling send.
    public static func isDestructiveControlLabel(_ label: String) -> Bool {
        let normalized = label
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .lowercased()
        let indicators = ["delete", "remove", "trash", "erase", "format", "uninstall", "reset", "clear", "supprimer", "effacer", "vider", "désinstaller", "réinitialiser", "حذف", "مسح", "إزالة", "ازالة"]
        let tokens = normalized.split { !$0.isLetter && !$0.isNumber }.map(String.init)
        return indicators.contains { tokens.contains($0) }
    }

    public static func isSendControlLabel(_ label: String) -> Bool {
        let normalized = label
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .lowercased()
        let tokens = normalized.split { !$0.isLetter && !$0.isNumber }.map(String.init)
        return indicators.contains { tokens.contains($0) }
    }
}
