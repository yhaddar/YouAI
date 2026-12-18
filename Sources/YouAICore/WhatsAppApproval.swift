import Foundation

/// In-memory, one-use approval binding for a WhatsApp message. Never persist this value:
/// it contains the exact recipient and message body shown to the user for approval.
public struct WhatsAppMessageApproval: Sendable, Equatable {
    public let approvalID: String
    public let recipient: String
    public let recipientPhoneSuffix: String?
    public let message: String
    public let expiresAt: Date
    public private(set) var consumed: Bool

    public init(approvalID: String, recipient: String, recipientPhoneSuffix: String? = nil, message: String, now: Date = .now, lifetime: TimeInterval = 300) {
        self.approvalID = approvalID
        self.recipient = recipient
        self.recipientPhoneSuffix = recipientPhoneSuffix
        self.message = message
        self.expiresAt = now.addingTimeInterval(max(1, min(lifetime, 600)))
        self.consumed = false
    }

    /// Approval is valid only for the exact staged recipient and exact message,
    /// before expiry, and only once. No normalization is applied to the payload.
    public mutating func consume(
        approvalID: String,
        recipient: String,
        recipientPhoneSuffix: String? = nil,
        message: String,
        now: Date = .now
    ) -> Bool {
        guard !consumed,
              now < expiresAt,
              self.approvalID == approvalID,
              self.recipient == recipient,
              self.recipientPhoneSuffix == recipientPhoneSuffix,
              self.message == message else { return false }
        consumed = true
        return true
    }
}

/// In-memory, one-use approval binding for an attachment. The file ID is an opaque
/// session-local identifier; the resolved URL and file bytes are never persisted.
public struct WhatsAppAttachmentApproval: Sendable, Equatable {
    public let approvalID: String
    public let recipient: String
    public let recipientPhoneSuffix: String?
    public let fileID: String
    public let caption: String
    public let expiresAt: Date
    public private(set) var consumed: Bool

    public init(approvalID: String, recipient: String, recipientPhoneSuffix: String? = nil, fileID: String, caption: String, now: Date = .now, lifetime: TimeInterval = 300) {
        self.approvalID = approvalID
        self.recipient = recipient
        self.recipientPhoneSuffix = recipientPhoneSuffix
        self.fileID = fileID
        self.caption = caption
        self.expiresAt = now.addingTimeInterval(max(1, min(lifetime, 600)))
        self.consumed = false
    }

    public mutating func consume(
        approvalID: String,
        recipient: String,
        recipientPhoneSuffix: String? = nil,
        fileID: String,
        caption: String,
        now: Date = .now
    ) -> Bool {
        guard !consumed,
              now < expiresAt,
              self.approvalID == approvalID,
              self.recipient == recipient,
              self.recipientPhoneSuffix == recipientPhoneSuffix,
              self.fileID == fileID,
              self.caption == caption else { return false }
        consumed = true
        return true
    }
}


/// Fail-closed policy for selecting a WhatsApp conversation. A visible duplicate
/// display name is ambiguous even when one of its rows is selected.
public enum WhatsAppConversationPolicy {
    public static func allowsSend(matchingVisibleRows: Int, selectedMatchingRows: Int) -> Bool {
        matchingVisibleRows == 1 && selectedMatchingRows == 1
    }

    public static func matchesPhoneSuffix(in visibleText: String, suffix: String) -> Bool {
        guard suffix.range(of: #"^[0-9]{4}$"#, options: .regularExpression) != nil else { return false }
        return String(visibleText.filter(\.isNumber)).hasSuffix(suffix)
    }

    public static func hasNewVisibleOccurrence(beforeCount: Int, afterCount: Int) -> Bool {
        beforeCount >= 0 && afterCount > beforeCount
    }

    public static func preservesFrontmostApplication(before: Int32?, after: Int32?) -> Bool {
        before == after
    }
}
