import CryptoKit
import Foundation
import Security

@MainActor
final class ConversationStore {
    static let shared = ConversationStore()

    struct Snapshot: Codable {
        let version: Int
        let messages: [ChatMessage]
        let conversation: [ProviderMessage]
    }

    private let service = "com.yhaddar.YouAI"
    private let account = "conversation-history-encryption-key"
    private let fileManager = FileManager.default

    private var historyURL: URL {
        let support = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
        return support
            .appendingPathComponent("YouAI", isDirectory: true)
            .appendingPathComponent("Conversation", isDirectory: true)
            .appendingPathComponent("history.aesgcm", isDirectory: false)
    }

    func save(messages: [ChatMessage], conversation: [ProviderMessage]) throws {
        let snapshot = Snapshot(version: 1, messages: messages, conversation: conversation)
        let plaintext = try JSONEncoder().encode(snapshot)
        let sealed = try AES.GCM.seal(plaintext, using: loadOrCreateKey())
        guard let combined = sealed.combined else {
            throw NSError(domain: "YouAI.ConversationStore", code: 1, userInfo: [NSLocalizedDescriptionKey: "Could not encrypt conversation history."])
        }

        let directory = historyURL.deletingLastPathComponent()
        try fileManager.createDirectory(
            at: directory,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
        try fileManager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: directory.path)
        try combined.write(to: historyURL, options: .atomic)
        try fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: historyURL.path)
    }

    func load() -> Snapshot? {
        guard fileManager.fileExists(atPath: historyURL.path),
              let combined = try? Data(contentsOf: historyURL),
              let sealed = try? AES.GCM.SealedBox(combined: combined) else {
            return nil
        }
        let existingKey: SymmetricKey?
        do {
            existingKey = try loadExistingKey()
        } catch {
            return nil
        }
        guard let existingKey,
              let plaintext = try? AES.GCM.open(sealed, using: existingKey),
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: plaintext),
              snapshot.version == 1 else {
            return nil
        }
        return snapshot
    }

    func clear() {
        try? fileManager.removeItem(at: historyURL)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }

    private func loadExistingKey() throws -> SymmetricKey? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data, data.count == 32 else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
        return SymmetricKey(data: data)
    }

    private func loadOrCreateKey() throws -> SymmetricKey {
        let identity: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        var query = identity
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: CFTypeRef?
        let readStatus = SecItemCopyMatching(query as CFDictionary, &result)
        if readStatus == errSecSuccess, let data = result as? Data, data.count == 32 {
            return SymmetricKey(data: data)
        }
        guard readStatus == errSecItemNotFound else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(readStatus))
        }

        let key = SymmetricKey(size: .bits256)
        let keyData = key.withUnsafeBytes { Data($0) }
        var item = identity
        item[kSecValueData as String] = keyData
        let addStatus = SecItemAdd(item as CFDictionary, nil)
        guard addStatus == errSecSuccess else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(addStatus))
        }
        return key
    }
}
