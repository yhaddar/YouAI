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
        "send", "resend", "submit", "forward", "share", "publish", "post", "attach", "attachment", "upload",
        "call", "dial", "buy", "purchase", "checkout", "pay", "order", "book", "reserve", "confirm", "subscribe",
        "envoyer", "transferer", "partager", "publier", "appeler", "telephoner",
        "acheter", "commander", "payer", "reserver", "confirmer", "joindre", "attacher", "televerser",
        "إرسال", "ارسال", "مشاركة", "نشر", "اتصال", "اتصل", "حجز", "تأكيد", "شراء", "دفع", "إرفاق", "ارفاق", "تحميل", "رفع"
    ]

    /// Generic accessibility clicks must never trigger an external side effect.
    /// Dedicated workflows must show the exact target and payload before enabling the action.
    public static func isPasteControlLabel(_ label: String) -> Bool {
        let normalized = label
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .lowercased()
        let tokens = normalized.split { !$0.isLetter && !$0.isNumber }.map(String.init)
        return ["paste", "coller", "لصق"].contains { tokens.contains($0) }
    }

    public static func isDestructiveControlLabel(_ label: String) -> Bool {
        let normalized = label
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .lowercased()
        let indicators = ["delete", "remove", "trash", "erase", "format", "uninstall", "reset", "clear", "supprimer", "effacer", "vider", "desinstaller", "reinitialiser", "حذف", "مسح", "إزالة", "ازالة"]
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


/// Restricts generic Accessibility clicks inside WhatsApp. Only selecting a
/// conversation row/cell or a small set of known navigation buttons is allowed.
/// Unknown/icon-only buttons are denied because their effect cannot be verified.
public enum WhatsAppInteractionPolicy {
    private static let safeNavigationButtons: Set<String> = [
        "chats", "calls", "status", "communities", "search",
        "new chat", "new conversation", "back", "close",
        "discussions", "appels", "statut", "communautes", "rechercher",
        "nouvelle discussion", "retour", "fermer",
        "المحادثات", "المكالمات", "الحالة", "المجتمعات", "بحث",
        "دردشة جديدة", "رجوع", "إغلاق"
    ]

    public static func shouldBlockClick(isWhatsAppContext: Bool, role: String, label: String) -> Bool {
        guard isWhatsAppContext else {
            return SendControlPolicy.isSendControlLabel(label)
        }

        if SendControlPolicy.isSendControlLabel(label)
            || SendControlPolicy.isPasteControlLabel(label) {
            return true
        }

        let normalizedLabel = label
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")

        let normalizedRole = role.trimmingCharacters(in: .whitespacesAndNewlines)
        if ["AXRow", "AXCell", "AXOutlineRow"].contains(normalizedRole) {
            return false
        }
        if normalizedRole == "AXButton" || normalizedRole == "AXPopUpButton" {
            return !safeNavigationButtons.contains(normalizedLabel)
        }
        return true
    }
}
