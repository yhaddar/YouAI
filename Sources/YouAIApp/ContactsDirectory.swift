import AppKit
import Contacts
import CryptoKit
import Foundation
import YouAICore

enum ContactsDirectoryError: LocalizedError {
    case accessDenied
    case contactNotFound
    case phoneNumberNotFound
    case invalidPhoneNumber
    case callHandlerUnavailable
    case preparedCallExpired

    var errorDescription: String? {
        switch self {
        case .accessDenied:
            return "YouAI does not have Contacts access. Allow it in System Settings → Privacy & Security → Contacts, then try again."
        case .contactNotFound:
            return "That contact is no longer available. Search Contacts again."
        case .phoneNumberNotFound:
            return "That phone number is no longer available on the selected contact."
        case .invalidPhoneNumber:
            return "The selected contact does not have a valid callable phone number."
        case .callHandlerUnavailable:
            return "macOS could not open the configured calling app for this phone number."
        case .preparedCallExpired:
            return "The approved call details are no longer available. Search the contact again before placing a call."
        }
    }
}

private struct ContactPhoneOption: Encodable, Sendable {
    let phone_index: Int
    let label: String
    let last_four_digits: String
}

private struct ContactSearchResult: Encodable, Sendable {
    let contact_id: String
    let name: String
    let organization: String?
    let email_domains: [String]
    let phone_options: [ContactPhoneOption]
}

private struct FetchedContactResult: Sendable {
    let identifier: String
    let result: ContactSearchResult
    let selectionCandidates: [ContactSelectionCandidate]
}

struct ContactsCallTarget: Sendable {
    let contactName: String
    let phoneLabel: String
    let phoneNumber: String
}

@MainActor
final class ContactsDirectory {
    private var contactIdentifiersByToken: [String: String] = [:]
    private var selectionCandidates: [ContactSelectionCandidate] = []
    private var preparedCallTargets: [String: ContactsCallTarget] = [:]

    func search(query rawQuery: String) async throws -> String {
        let query = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty, query.count <= 100 else {
            throw LocalToolError.invalidArguments
        }
        try await ensureContactsAccess()

        // Contacts fetch APIs perform synchronous I/O; keep that work off the UI thread.
        let fetched = try await Task.detached(priority: .userInitiated) { () throws -> [FetchedContactResult] in
            let backgroundStore = CNContactStore()
            let keys: [CNKeyDescriptor] = [
                CNContactGivenNameKey as CNKeyDescriptor,
                CNContactFamilyNameKey as CNKeyDescriptor,
                CNContactOrganizationNameKey as CNKeyDescriptor,
                CNContactEmailAddressesKey as CNKeyDescriptor,
                CNContactPhoneNumbersKey as CNKeyDescriptor
            ]
            let request = CNContactFetchRequest(keysToFetch: keys)
            let queryDigits = query.filter(\.isNumber)
            let phoneQuery = queryDigits.count >= 3 && query.allSatisfy {
                $0.isNumber || ["+", "-", "(", ")", " ", "."].contains($0)
            }
            if !phoneQuery {
                request.predicate = CNContact.predicateForContacts(matchingName: query)
            }

            var matches: [CNContact] = []
            try backgroundStore.enumerateContacts(with: request) { contact, stop in
                guard !contact.phoneNumbers.isEmpty else { return }
                if phoneQuery {
                    let hasMatchingNumber = contact.phoneNumbers.contains { phone in
                        phone.value.stringValue.filter(\.isNumber).contains(queryDigits)
                    }
                    guard hasMatchingNumber else { return }
                }
                matches.append(contact)
                if matches.count >= 10 { stop.pointee = true }
            }

            return matches.map { contact in
                let token = UUID().uuidString
                let name = [contact.givenName, contact.familyName]
                    .filter { !$0.isEmpty }
                    .joined(separator: " ")
                let displayName = name.isEmpty ? "Unnamed contact" : name
                let organization = contact.organizationName.trimmingCharacters(in: .whitespacesAndNewlines)
                let emailDomains = Array(Set(contact.emailAddresses.compactMap { item -> String? in
                    let address = String(item.value)
                    guard let separator = address.lastIndex(of: "@") else { return nil }
                    let domain = String(address[address.index(after: separator)...]).lowercased()
                    return domain.isEmpty ? nil : domain
                })).sorted()
                let options = contact.phoneNumbers.enumerated().map { index, item in
                    let digits = item.value.stringValue.filter(\.isNumber)
                    let label = item.label.map {
                        CNLabeledValue<NSString>.localizedString(forLabel: $0)
                    } ?? "Phone"
                    return ContactPhoneOption(
                        phone_index: index,
                        label: label,
                        last_four_digits: String(digits.suffix(4))
                    )
                }
                let candidates = contact.phoneNumbers.enumerated().map { index, item in
                    let label = item.label.map {
                        CNLabeledValue<NSString>.localizedString(forLabel: $0)
                    } ?? "Phone"
                    let digits = item.value.stringValue.filter(\.isNumber)
                    return ContactSelectionCandidate(
                        contactID: token,
                        name: displayName,
                        organization: organization.isEmpty ? nil : organization,
                        emailDomain: emailDomains.first,
                        phoneIndex: index,
                        phoneFingerprint: Self.phoneFingerprint(item.value.stringValue),
                        phoneLabel: label,
                        lastFourDigits: String(digits.suffix(4))
                    )
                }
                return FetchedContactResult(
                    identifier: contact.identifier,
                    result: ContactSearchResult(
                        contact_id: token,
                        name: displayName,
                        organization: organization.isEmpty ? nil : organization,
                        email_domains: emailDomains,
                        phone_options: options
                    ),
                    selectionCandidates: candidates
                )
            }
        }.value

        contactIdentifiersByToken = Dictionary(
            uniqueKeysWithValues: fetched.map { ($0.result.contact_id, $0.identifier) }
        )
        selectionCandidates = fetched.flatMap(\.selectionCandidates)
        let requiresChoice = ContactSelectionPolicy.requiresExplicitSelection(selectionCandidates)
        let data = try JSONEncoder().encode(fetched.map { $0.result })
        return "Matching Contacts (maximum 10). Phone numbers and full email addresses stay on this Mac; results expose phone labels, last four digits, optional organization and email domains. Every phone option is a separate exact selection using contact_id + phone_index. Explicit user choice required: \(requiresChoice). Never guess between multiple options. Results: \(String(data: data, encoding: .utf8) ?? "[]")"
    }

    func whatsAppTarget(contactID: String, phoneIndex: Int) async throws -> ContactsCallTarget {
        guard ContactSelectionPolicy.selected(
            contactID: contactID,
            phoneIndex: phoneIndex,
            from: selectionCandidates
        ) != nil else {
            throw ContactsDirectoryError.phoneNumberNotFound
        }
        let temporaryApprovalID = "whatsapp-contact-\(UUID().uuidString)"
        let target = try await callTarget(
            contactID: contactID,
            phoneIndex: phoneIndex,
            approvalID: temporaryApprovalID
        )
        discardPreparedCall(approvalID: temporaryApprovalID)
        return target
    }

    func callTarget(contactID: String, phoneIndex: Int, approvalID: String) async throws -> ContactsCallTarget {
        guard let candidate = ContactSelectionPolicy.selected(
            contactID: contactID,
            phoneIndex: phoneIndex,
            from: selectionCandidates
        ),
              let identifier = contactIdentifiersByToken[contactID] else {
            throw ContactsDirectoryError.contactNotFound
        }

        let target = try await Task.detached(priority: .userInitiated) { () throws -> ContactsCallTarget in
            let backgroundStore = CNContactStore()
            let keys: [CNKeyDescriptor] = [
                CNContactGivenNameKey as CNKeyDescriptor,
                CNContactFamilyNameKey as CNKeyDescriptor,
                CNContactPhoneNumbersKey as CNKeyDescriptor
            ]
            let contact = try backgroundStore.unifiedContact(withIdentifier: identifier, keysToFetch: keys)
            guard contact.phoneNumbers.indices.contains(phoneIndex) else {
                throw ContactsDirectoryError.phoneNumberNotFound
            }
            let selected = contact.phoneNumbers[phoneIndex]
            let rawNumber = selected.value.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let normalized = TelephoneNumberPolicy.normalize(rawNumber) else {
                throw ContactsDirectoryError.invalidPhoneNumber
            }
            let name = [contact.givenName, contact.familyName]
                .filter { !$0.isEmpty }
                .joined(separator: " ")
            let phoneLabel = selected.label.map {
                CNLabeledValue<NSString>.localizedString(forLabel: $0)
            } ?? "Phone"
            return ContactsCallTarget(
                contactName: name.isEmpty ? "Unnamed contact" : name,
                phoneLabel: phoneLabel,
                phoneNumber: normalized
            )
        }.value
        guard ContactSelectionPolicy.matchesCurrentNumber(
            candidate: candidate,
            currentFingerprint: Self.phoneFingerprint(target.phoneNumber)
        ) else {
            throw ContactsDirectoryError.phoneNumberNotFound
        }
        preparedCallTargets[approvalID] = target
        return target
    }

    private static func phoneFingerprint(_ rawValue: String) -> String? {
        guard let normalized = TelephoneNumberPolicy.normalize(rawValue) else { return nil }
        return SHA256.hash(data: Data(normalized.utf8))
            .map { String(format: "%02x", $0) }
            .joined()
    }

    func discardPreparedCall(approvalID: String) {
        preparedCallTargets.removeValue(forKey: approvalID)
    }

    func requestCall(approvalID: String) async throws -> String {
        guard let target = preparedCallTargets.removeValue(forKey: approvalID) else {
            throw ContactsDirectoryError.preparedCallExpired
        }
        var components = URLComponents()
        components.scheme = "tel"
        components.path = target.phoneNumber
        guard let url = components.url, NSWorkspace.shared.open(url) else {
            throw ContactsDirectoryError.callHandlerUnavailable
        }
        return "Asked macOS to open a call to \(target.contactName) using the configured calling app. The full phone number remains local. This confirms only that the handoff was requested; it does not confirm that the call connected."
    }

    private func ensureContactsAccess() async throws {
        let status = CNContactStore.authorizationStatus(for: .contacts)
        if status == .authorized {
            return
        }
        switch status {
        case .notDetermined:
            let permissionStore = CNContactStore()
            let granted = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Bool, Error>) in
                permissionStore.requestAccess(for: .contacts) { granted, error in
                    if let error {
                        continuation.resume(throwing: error)
                    } else {
                        continuation.resume(returning: granted)
                    }
                }
            }
            guard granted else { throw ContactsDirectoryError.accessDenied }
        case .denied, .restricted:
            throw ContactsDirectoryError.accessDenied
        case .authorized:
            return
        @unknown default:
            throw ContactsDirectoryError.accessDenied
        }
    }
}
