import AppKit
import Contacts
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
    let index: Int
    let label: String
    let last_four_digits: String
}

private struct ContactSearchResult: Encodable, Sendable {
    let contact_id: String
    let name: String
    let phone_options: [ContactPhoneOption]
}

private struct FetchedContactResult: Sendable {
    let identifier: String
    let result: ContactSearchResult
}

struct ContactsCallTarget: Sendable {
    let contactName: String
    let phoneLabel: String
    let phoneNumber: String
}

@MainActor
final class ContactsDirectory {
    private var contactIdentifiersByToken: [String: String] = [:]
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
                let options = contact.phoneNumbers.enumerated().map { index, item in
                    let digits = item.value.stringValue.filter(\.isNumber)
                    let label = item.label.map {
                        CNLabeledValue<NSString>.localizedString(forLabel: $0)
                    } ?? "Phone"
                    return ContactPhoneOption(
                        index: index,
                        label: label,
                        last_four_digits: String(digits.suffix(4))
                    )
                }
                return FetchedContactResult(
                    identifier: contact.identifier,
                    result: ContactSearchResult(
                        contact_id: token,
                        name: name.isEmpty ? "Unnamed contact" : name,
                        phone_options: options
                    )
                )
            }
        }.value

        contactIdentifiersByToken = Dictionary(
            uniqueKeysWithValues: fetched.map { ($0.result.contact_id, $0.identifier) }
        )
        let data = try JSONEncoder().encode(fetched.map { $0.result })
        return "Matching contacts (maximum 10). Phone numbers are kept on this Mac; only the last four digits and labels are returned: \(String(data: data, encoding: .utf8) ?? "[]")"
    }

    func callTarget(contactID: String, phoneIndex: Int, approvalID: String) async throws -> ContactsCallTarget {
        guard let identifier = contactIdentifiersByToken[contactID] else {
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
        preparedCallTargets[approvalID] = target
        return target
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
