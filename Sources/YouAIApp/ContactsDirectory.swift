import AppKit
import Contacts
import Foundation

enum ContactsDirectoryError: LocalizedError {
    case accessDenied
    case contactNotFound
    case phoneNumberNotFound
    case invalidPhoneNumber
    case callHandlerUnavailable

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
        }
    }
}

@MainActor
final class ContactsDirectory {
    struct CallTarget {
        let contactID: String
        let contactName: String
        let phoneLabel: String
        let phoneNumber: String
    }

    private struct PhoneOption: Encodable {
        let index: Int
        let label: String
        let lastFourDigits: String
    }

    private struct ContactResult: Encodable {
        let contactID: String
        let name: String
        let phoneOptions: [PhoneOption]
    }

    private let store = CNContactStore()
    private var contactsByToken: [String: CNContact] = [:]

    func search(query rawQuery: String) async throws -> String {
        let query = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty, query.count <= 100 else {
            throw LocalToolError.invalidArguments
        }
        try await ensureContactsAccess()

        let keys: [CNKeyDescriptor] = [
            CNContactGivenNameKey as CNKeyDescriptor,
            CNContactFamilyNameKey as CNKeyDescriptor,
            CNContactPhoneNumbersKey as CNKeyDescriptor
        ]
        let request = CNContactFetchRequest(keysToFetch: keys)
        let digits = query.filter(\.isNumber)
        let phoneQuery = digits.count >= 3 && query.allSatisfy {
            $0.isNumber || ["+", "-", "(", ")", " ", "."].contains($0)
        }
        request.predicate = phoneQuery
            ? CNContact.predicateForContacts(matchingPhoneNumber: query)
            : CNContact.predicateForContacts(matchingName: query)

        var matches: [CNContact] = []
        try store.enumerateContacts(with: request) { contact, stop in
            if !contact.phoneNumbers.isEmpty {
                matches.append(contact)
            }
            if matches.count >= 10 { stop.pointee = true }
        }

        contactsByToken.removeAll()
        let results = matches.map { contact -> ContactResult in
            let token = UUID().uuidString
            contactsByToken[token] = contact
            let name = [contact.givenName, contact.familyName]
                .filter { !$0.isEmpty }
                .joined(separator: " ")
            let options = contact.phoneNumbers.enumerated().map { index, item in
                let digits = item.value.stringValue.filter(\.isNumber)
                return PhoneOption(
                    index: index,
                    label: item.label.map { CNLabeledValue<NSString>.localizedString(forLabel: $0) } ?? "Phone",
                    lastFourDigits: String(digits.suffix(4))
                )
            }
            return ContactResult(
                contactID: token,
                name: name.isEmpty ? "Unnamed contact" : name,
                phoneOptions: options
            )
        }
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        let data = try encoder.encode(results)
        return "Matching contacts (maximum 10). Phone numbers are kept on this Mac; only the last four digits and labels are returned: \(String(data: data, encoding: .utf8) ?? "[]")"
    }

    func callTarget(contactID: String, phoneIndex: Int) throws -> CallTarget {
        guard let contact = contactsByToken[contactID] else {
            throw ContactsDirectoryError.contactNotFound
        }
        guard contact.phoneNumbers.indices.contains(phoneIndex) else {
            throw ContactsDirectoryError.phoneNumberNotFound
        }
        let selected = contact.phoneNumbers[phoneIndex]
        let rawNumber = selected.value.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalized = String(rawNumber.enumerated().compactMap { index, character in
            character.isNumber || (index == 0 && character == "+") ? character : nil
        })
        let digitCount = normalized.filter(\.isNumber).count
        guard (7...15).contains(digitCount) else {
            throw ContactsDirectoryError.invalidPhoneNumber
        }
        let name = [contact.givenName, contact.familyName]
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        return CallTarget(
            contactID: contactID,
            contactName: name.isEmpty ? "Unnamed contact" : name,
            phoneLabel: selected.label ?? "Phone",
            phoneNumber: normalized
        )
    }

    func requestCall(contactID: String, phoneIndex: Int) throws -> String {
        let target = try callTarget(contactID: contactID, phoneIndex: phoneIndex)
        var components = URLComponents()
        components.scheme = "tel"
        components.path = target.phoneNumber
        guard let url = components.url, NSWorkspace.shared.open(url) else {
            throw ContactsDirectoryError.callHandlerUnavailable
        }
        return "Asked macOS to open a call to \(target.contactName) at \(target.phoneNumber) using the configured calling app. This confirms only that the handoff was requested; it does not confirm that the call connected."
    }

    private func ensureContactsAccess() async throws {
        switch CNContactStore.authorizationStatus(for: .contacts) {
        case .authorized:
            return
        case .notDetermined:
            let granted: Bool = try await withCheckedThrowingContinuation { continuation in
                store.requestAccess(for: .contacts) { granted, error in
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
        @unknown default:
            throw ContactsDirectoryError.accessDenied
        }
    }
}
