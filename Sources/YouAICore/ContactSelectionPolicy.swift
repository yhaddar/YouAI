import Foundation

/// A privacy-minimal option representing one exact Contacts entry and one phone number.
/// The full phone number and raw email address never leave the macOS Contacts service.
public struct ContactSelectionCandidate: Codable, Sendable, Equatable, Identifiable {
    public let contactID: String
    public let name: String
    public let organization: String?
    public let emailDomain: String?
    public let phoneIndex: Int
    /// Local-only digest of the full normalized number. Never returned in search results.
    public let phoneFingerprint: String?
    public let phoneLabel: String
    public let lastFourDigits: String

    public var id: String { "\(contactID):\(phoneIndex)" }

    public init(
        contactID: String,
        name: String,
        organization: String? = nil,
        emailDomain: String? = nil,
        phoneIndex: Int,
        phoneFingerprint: String? = nil,
        phoneLabel: String,
        lastFourDigits: String
    ) {
        self.contactID = contactID
        self.name = name
        self.organization = organization
        self.emailDomain = emailDomain
        self.phoneIndex = phoneIndex
        self.phoneFingerprint = phoneFingerprint
        self.phoneLabel = phoneLabel
        self.lastFourDigits = String(lastFourDigits.filter(\.isNumber).suffix(4))
    }
}

public enum ContactSelectionPolicy {
    /// Never silently choose when a search returned multiple contact/phone options,
    /// including duplicate names or a number shared by multiple Contacts entries.
    public static func requiresExplicitSelection(_ candidates: [ContactSelectionCandidate]) -> Bool {
        candidates.count > 1
    }

    /// Resolves only an exact, unique contact token + phone index pair.
    public static func selected(
        contactID: String?,
        phoneIndex: Int?,
        from candidates: [ContactSelectionCandidate]
    ) -> ContactSelectionCandidate? {
        guard let contactID, let phoneIndex else { return nil }
        let matches = candidates.filter { $0.contactID == contactID && $0.phoneIndex == phoneIndex }
        guard matches.count == 1 else { return nil }
        return matches[0]
    }

    /// Confirms the exact locally resolved phone number has not changed since search.
    public static func matchesCurrentNumber(
        candidate: ContactSelectionCandidate,
        currentFingerprint: String?
    ) -> Bool {
        guard let expected = candidate.phoneFingerprint, let currentFingerprint else { return false }
        return expected == currentFingerprint
    }
}
