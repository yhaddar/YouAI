import CryptoKit
import Foundation
import SwiftUI
import Security
import YouAICore

@MainActor
final class TaskHistoryStore: ObservableObject {
    static let shared = TaskHistoryStore()
    @Published private(set) var records: [TaskHistoryRecord] = []
    private let fileManager = FileManager.default
    private let maximumRecords = 100
    private let keychainService = "com.yhaddar.YouAI"
    private let keychainAccount = "task-history-encryption-key"

    private var storageURL: URL {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
        return base.appendingPathComponent("YouAI", isDirectory: true)
            .appendingPathComponent("Tasks", isDirectory: true)
            .appendingPathComponent("history.json")
    }

    private init() {
        load()
        recoverInterruptedTasks()
    }

    func begin(id: UUID, title: String) {
        records.removeAll { $0.id == id }
        records.insert(TaskHistoryRecord(id: id, title: Self.safeTitle(title)), at: 0)
        trimAndSave()
    }

    func update(id: UUID, state: AgentState) {
        guard let index = records.firstIndex(where: { $0.id == id }) else { return }
        records[index].status = TaskHistoryStatus(agentState: state)
        records[index].updatedAt = .now
        save()
    }

    func clear() {
        records.removeAll()
        save()
    }

    private func load() {
        guard let combined = try? Data(contentsOf: storageURL),
              let sealed = try? AES.GCM.SealedBox(combined: combined) else { return }
        let existingKey: SymmetricKey?
        do {
            existingKey = try loadExistingKey()
        } catch {
            return
        }
        guard let existingKey,
              let plaintext = try? AES.GCM.open(sealed, using: existingKey),
              let decoded = try? JSONDecoder().decode([TaskHistoryRecord].self, from: plaintext) else { return }
        records = Array(decoded.sorted { $0.updatedAt > $1.updatedAt }.prefix(maximumRecords))
    }

    private func recoverInterruptedTasks() {
        var changed = false
        for index in records.indices where !records[index].status.isTerminal {
            records[index].status = .interrupted
            records[index].updatedAt = .now
            changed = true
        }
        if changed { save() }
    }

    private func trimAndSave() {
        if records.count > maximumRecords { records = Array(records.prefix(maximumRecords)) }
        save()
    }

    private func save() {
        do {
            let directory = storageURL.deletingLastPathComponent()
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            try fileManager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: directory.path)
            let plaintext = try JSONEncoder().encode(records)
            let sealed = try AES.GCM.seal(plaintext, using: loadOrCreateKey())
            guard let data = sealed.combined else { throw CocoaError(.fileWriteUnknown) }
            try data.write(to: storageURL, options: .atomic)
            try fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: storageURL.path)
        } catch {
            NSLog("YouAI task history could not be saved: %@", error.localizedDescription)
        }
    }

    private func loadExistingKey() throws -> SymmetricKey? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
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
        if let existing = try loadExistingKey() { return existing }
        let key = SymmetricKey(size: .bits256)
        let data = key.withUnsafeBytes { Data($0) }
        let item: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            kSecValueData as String: data
        ]
        let status = SecItemAdd(item as CFDictionary, nil)
        guard status == errSecSuccess else {
            if status == errSecDuplicateItem, let existing = try loadExistingKey() { return existing }
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
        return key
    }

    private static func safeTitle(_ title: String) -> String {
        let normalized = title.replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return String(normalized.prefix(120))
    }
}

struct TaskHistorySection: View {
    @StateObject private var store = TaskHistoryStore.shared
    @State private var showingClearConfirmation = false

    var body: some View {
        Section("Recent tasks") {
            if store.records.isEmpty {
                Text("No task history yet.").foregroundStyle(.secondary)
            } else {
                ForEach(store.records.prefix(12)) { record in
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(record.title).lineLimit(2)
                            Text(record.updatedAt.formatted(date: .abbreviated, time: .shortened))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(label(for: record.status))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(color(for: record.status))
                    }
                }
            }
            Text("History is stored locally with encryption. Tasks interrupted by quitting or a crash are marked Interrupted and are never automatically replayed.")
                .font(.caption).foregroundStyle(.secondary)
            Button("Clear task history", role: .destructive) {
                showingClearConfirmation = true
            }
            .disabled(store.records.isEmpty)
            .alert("Clear task history?", isPresented: $showingClearConfirmation) {
                Button("Cancel", role: .cancel) { }
                Button("Clear History", role: .destructive) { store.clear() }
            } message: {
                Text("This permanently removes the locally saved task list. It does not undo actions already completed in other apps.")
            }
        }
    }

    private func label(for status: TaskHistoryStatus) -> String {
        switch status {
        case .planning: return "Planning"
        case .awaitingApproval: return "Needs approval"
        case .executing: return "Running"
        case .succeeded: return "Completed"
        case .failed: return "Failed"
        case .cancelled: return "Stopped"
        case .interrupted: return "Interrupted"
        }
    }

    private func color(for status: TaskHistoryStatus) -> Color {
        switch status {
        case .succeeded: return .green
        case .failed, .interrupted: return .red
        case .awaitingApproval: return .orange
        default: return .secondary
        }
    }
}
