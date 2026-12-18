import CryptoKit
import Foundation
import SwiftUI
import Security
import YouAICore

extension Notification.Name {
    static let youAITaskHistoryCleared = Notification.Name("YouAI.TaskHistoryCleared")
}

@MainActor
final class TaskHistoryStore: ObservableObject {
    static let shared = TaskHistoryStore()
    @Published private(set) var records: [TaskHistoryRecord] = []
    @Published private(set) var queuedTasks: [QueuedTask] = []
    @Published private(set) var storageIssue: String?
    @Published private(set) var requestedResumePrompt: String?
    private var storageIsWritable = true
    private let fileManager = FileManager.default
    private let maximumRecords = 100
    private let maximumQueuedTasks = 5
    private struct PersistedArchive: Codable {
        let schemaVersion: Int
        let records: [TaskHistoryRecord]
        let queuedTasks: [QueuedTask]?
    }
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
        markUncertainInFlightSteps()
    }

    func setQueuedTasks(_ tasks: [QueuedTask]) {
        queuedTasks = Array(tasks.filter {
            let prompt = $0.prompt.trimmingCharacters(in: .whitespacesAndNewlines)
            return !prompt.isEmpty && prompt.count <= TaskQueue.maximumPromptLength
        }.prefix(maximumQueuedTasks))
        save()
    }

    /// Atomically moves a queued prompt into task history before execution starts.
    /// Reusing the queue item's ID makes a crash between dequeue and execution
    /// recoverable without leaving a duplicate queued copy.
    func beginQueuedTask(_ task: QueuedTask) {
        queuedTasks.removeAll { $0.id == task.id }
        records.removeAll { $0.id == task.id }
        let canSafelyRecreatePrompt = !task.prompt.isEmpty && task.prompt.count <= TaskQueue.maximumPromptLength
        records.insert(
            TaskHistoryRecord(
                id: task.id,
                title: Self.safeTitle(task.prompt),
                resumeSafety: canSafelyRecreatePrompt,
                resumePrompt: canSafelyRecreatePrompt ? task.prompt : nil
            ),
            at: 0
        )
        trimAndSave()
    }

    func begin(id: UUID, title: String) {
        records.removeAll { $0.id == id }
        // The history title is capped and single-line. Only expose a resume
        // action when that representation is byte-for-byte the original prompt.
        let canSafelyRecreatePrompt = !title.isEmpty && title.count <= TaskQueue.maximumPromptLength
        records.insert(
            TaskHistoryRecord(
                id: id,
                title: Self.safeTitle(title),
                resumeSafety: canSafelyRecreatePrompt,
                resumePrompt: canSafelyRecreatePrompt ? title : nil
            ),
            at: 0
        )
        trimAndSave()
    }

    func markNotResumable(id: UUID) {
        guard let index = records.firstIndex(where: { $0.id == id }) else { return }
        records[index].resumeSafety = false
        records[index].updatedAt = .now
        save()
    }

    func update(id: UUID, state: AgentState) {
        guard let index = records.firstIndex(where: { $0.id == id }) else { return }
        records[index].status = TaskHistoryStatus(agentState: state)
        // Once execution or approval has begun, replaying the original prompt
        // could duplicate a side effect. Safety only moves from true to false.
        if state == .executing || state == .awaitingApproval {
            records[index].resumeSafety = false
        }
        records[index].updatedAt = .now
        save()
    }

    func recordCheckpoint(
        taskID: UUID,
        toolCallID: String,
        action: String,
        phase: TaskStepPhase,
        idempotencyDigest: String? = nil
    ) {
        guard let recordIndex = records.firstIndex(where: { $0.id == taskID }),
              action.range(of: #"^[a-z_]{1,64}$"#, options: .regularExpression) != nil,
              !toolCallID.isEmpty, toolCallID.count <= 160,
              idempotencyDigest == nil || idempotencyDigest?.range(of: #"^[a-f0-9]{64}$"#, options: .regularExpression) != nil else { return }

        var checkpoints = records[recordIndex].checkpoints ?? []
        let stepIndex = checkpoints.firstIndex(where: {
            $0.toolCallID == toolCallID || (idempotencyDigest != nil && $0.idempotencyDigest == idempotencyDigest)
        })
        if let stepIndex {
            let existingPhase = checkpoints[stepIndex].phase
            let isTerminalOrInFlight = [.executing, .completed, .failed, .uncertain, .cancelled].contains(existingPhase)
            if !(isTerminalOrInFlight && [.prepared, .awaitingApproval].contains(phase)) {
                checkpoints[stepIndex].phase = phase
                checkpoints[stepIndex].updatedAt = .now
            }
            if checkpoints[stepIndex].idempotencyDigest == nil {
                checkpoints[stepIndex].idempotencyDigest = idempotencyDigest
            }
        } else {
            guard checkpoints.count < 100 else { return }
            checkpoints.append(TaskStepCheckpoint(
                sequence: checkpoints.count,
                toolCallID: toolCallID,
                action: action,
                idempotencyDigest: idempotencyDigest,
                phase: phase
            ))
        }
        records[recordIndex].checkpoints = checkpoints
        if phase == .awaitingApproval || phase == .executing || phase == .completed || phase == .uncertain || phase == .failed {
            records[recordIndex].resumeSafety = false
        }
        records[recordIndex].updatedAt = .now
        save()
    }

    func hasSideEffectIntent(taskID: UUID, idempotencyDigest: String) -> Bool {
        guard let record = records.first(where: { $0.id == taskID }) else { return false }
        return (record.checkpoints ?? []).contains { $0.idempotencyDigest == idempotencyDigest }
    }

    /// Durably records intent before prepare() can stage a draft or mutate another app.
    /// Fails closed if the encrypted journal cannot be saved.
    func recordPreparedSideEffect(
        taskID: UUID,
        toolCallID: String,
        action: String,
        idempotencyDigest: String
    ) -> Bool {
        guard let recordIndex = records.firstIndex(where: { $0.id == taskID }),
              action.range(of: #"^[a-z_]{1,64}$"#, options: .regularExpression) != nil,
              !toolCallID.isEmpty, toolCallID.count <= 160,
              idempotencyDigest.range(of: #"^[a-f0-9]{64}$"#, options: .regularExpression) != nil else {
            return false
        }
        var checkpoints = records[recordIndex].checkpoints ?? []
        guard !checkpoints.contains(where: { $0.idempotencyDigest == idempotencyDigest }),
              checkpoints.count < 100 else { return false }
        checkpoints.append(TaskStepCheckpoint(
            sequence: checkpoints.count,
            toolCallID: toolCallID,
            action: action,
            idempotencyDigest: idempotencyDigest,
            phase: .prepared
        ))
        records[recordIndex].checkpoints = checkpoints
        records[recordIndex].updatedAt = .now
        save()
        return storageIsWritable && storageIssue == nil
    }

    /// Atomically reserves a side-effect intent before its external action begins.
    /// An executing/completed/failed/uncertain/cancelled intent is never replayed.
    func reserveSideEffect(
        taskID: UUID,
        toolCallID: String,
        action: String,
        idempotencyDigest: String
    ) -> Bool {
        guard let recordIndex = records.firstIndex(where: { $0.id == taskID }),
              action.range(of: #"^[a-z_]{1,64}$"#, options: .regularExpression) != nil,
              !toolCallID.isEmpty, toolCallID.count <= 160,
              idempotencyDigest.range(of: #"^[a-f0-9]{64}$"#, options: .regularExpression) != nil else {
            return false
        }

        var checkpoints = records[recordIndex].checkpoints ?? []
        if let index = checkpoints.firstIndex(where: { $0.idempotencyDigest == idempotencyDigest }) {
            guard TaskIdempotencyPolicy.mayBegin(existingPhase: checkpoints[index].phase) else {
                return false
            }
            checkpoints[index].phase = .executing
            checkpoints[index].updatedAt = .now
        } else {
            guard checkpoints.count < 100 else { return false }
            checkpoints.append(TaskStepCheckpoint(
                sequence: checkpoints.count,
                toolCallID: toolCallID,
                action: action,
                idempotencyDigest: idempotencyDigest,
                phase: .executing
            ))
        }
        records[recordIndex].checkpoints = checkpoints
        records[recordIndex].resumeSafety = false
        records[recordIndex].updatedAt = .now
        save()
        return storageIsWritable && storageIssue == nil
    }

    func markUncertainInFlightSteps() {
        var anyChanged = false
        for recordIndex in records.indices {
            guard records[recordIndex].status == .interrupted,
                  var checkpoints = records[recordIndex].checkpoints else { continue }
            var changed = false
            for stepIndex in checkpoints.indices where (
                checkpoints[stepIndex].phase == .executing
                    || checkpoints[stepIndex].phase == .awaitingApproval
                    || (checkpoints[stepIndex].phase == .prepared && checkpoints[stepIndex].idempotencyDigest != nil)
            ) {
                checkpoints[stepIndex].phase = .uncertain
                checkpoints[stepIndex].updatedAt = .now
                changed = true
            }
            if changed {
                records[recordIndex].checkpoints = checkpoints
                records[recordIndex].updatedAt = .now
                anyChanged = true
            }
        }
        if anyChanged { save() }
    }

    func requestResumeFromStart(_ record: TaskHistoryRecord) {
        guard record.canResumeFromStart else { return }
        requestedResumePrompt = record.resumePrompt.flatMap { $0.isEmpty ? nil : $0 } ?? record.title
    }

    func consumeResumeRequest() -> String? {
        defer { requestedResumePrompt = nil }
        return requestedResumePrompt
    }

    func clear() {
        if !storageIsWritable {
            do {
                if fileManager.fileExists(atPath: storageURL.path) {
                    try fileManager.removeItem(at: storageURL)
                }
                storageIsWritable = true
                storageIssue = nil
            } catch {
                storageIssue = "Saved task history couldn't be cleared. Check file permissions and try again."
                return
            }
        }
        records.removeAll()
        queuedTasks.removeAll()
        save()
        if storageIssue == nil {
            NotificationCenter.default.post(name: .youAITaskHistoryCleared, object: nil)
        }
    }

    private func load() {
        guard fileManager.fileExists(atPath: storageURL.path) else { return }

        let combined: Data
        do {
            combined = try Data(contentsOf: storageURL)
        } catch {
            markLoadFailure("Saved task history couldn't be read. The existing file was left in place.")
            return
        }

        let sealed: AES.GCM.SealedBox
        do {
            sealed = try AES.GCM.SealedBox(combined: combined)
        } catch {
            markLoadFailure("Saved task history appears damaged. The existing file was left in place.")
            return
        }

        let existingKey: SymmetricKey?
        do {
            existingKey = try loadExistingKey()
        } catch {
            markLoadFailure("The task-history encryption key is unavailable. The existing file was left in place.")
            return
        }
        guard let existingKey else {
            markLoadFailure("The task-history encryption key is missing. The existing file was left in place.")
            return
        }

        do {
            let plaintext = try AES.GCM.open(sealed, using: existingKey)
            if let archive = try? JSONDecoder().decode(PersistedArchive.self, from: plaintext),
               archive.schemaVersion == 2 {
                records = Array(archive.records.sorted { $0.updatedAt > $1.updatedAt }.prefix(maximumRecords))
                queuedTasks = Array((archive.queuedTasks ?? []).prefix(maximumQueuedTasks))
            } else {
                // Backward compatibility with the original encrypted [TaskHistoryRecord] format.
                let decoded = try JSONDecoder().decode([TaskHistoryRecord].self, from: plaintext)
                records = Array(decoded.sorted { $0.updatedAt > $1.updatedAt }.prefix(maximumRecords))
                queuedTasks = []
            }
        } catch {
            markLoadFailure("Saved task history couldn't be decrypted. The existing file was left in place.")
        }
    }

    private func markLoadFailure(_ message: String) {
        storageIssue = message
        storageIsWritable = false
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
        guard storageIsWritable else { return }
        do {
            let directory = storageURL.deletingLastPathComponent()
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            try fileManager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: directory.path)
            let archive = PersistedArchive(schemaVersion: 2, records: records, queuedTasks: queuedTasks)
            let plaintext = try JSONEncoder().encode(archive)
            let sealed = try AES.GCM.seal(plaintext, using: loadOrCreateKey())
            guard let data = sealed.combined else { throw CocoaError(.fileWriteUnknown) }
            try data.write(to: storageURL, options: .atomic)
            try fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: storageURL.path)
            storageIssue = nil
        } catch {
            storageIssue = "Task history couldn't be saved. Check available disk space and Keychain access."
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
    @State private var resumeCandidate: TaskHistoryRecord?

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
                        VStack(alignment: .trailing, spacing: 5) {
                            if record.requiresManualReconciliation {
                                Text("Check target app before retrying")
                                    .font(.caption.weight(.medium)).foregroundStyle(.orange)
                                ForEach((record.checkpoints ?? []).filter {
                                    [.executing, .awaitingApproval, .uncertain, .failed].contains($0.phase)
                                }) { checkpoint in
                                    Text("\(checkpoint.action.replacingOccurrences(of: "_", with: " ")) · \(checkpoint.phase.rawValue)")
                                        .font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                            Text(label(for: record.status))
                                .font(.caption.weight(.medium))
                                .foregroundStyle(color(for: record.status))
                            if record.canResumeFromStart {
                                Button("Review & Resume") { resumeCandidate = record }
                                    .font(.caption)
                            }
                        }
                    }
                }
            }
            if let storageIssue = store.storageIssue {
                Text(storageIssue)
                    .font(.caption).foregroundStyle(.orange)
            }
            Text("Task history and safe-resume prompts are encrypted locally. Step checkpoints contain action names and lifecycle markers only—not tool arguments, recipients, file paths, document contents or UI element IDs. Interrupted in-flight actions are marked uncertain and must be checked manually; they are never replayed automatically.")
                .font(.caption).foregroundStyle(.secondary)
            Button("Clear task history and queue", role: .destructive) {
                showingClearConfirmation = true
            }
            .disabled(store.records.isEmpty && store.queuedTasks.isEmpty && store.storageIssue == nil)
            .alert("Clear task history and queued prompts?", isPresented: $showingClearConfirmation) {
                Button("Cancel", role: .cancel) { }
                Button("Clear History & Queue", role: .destructive) { store.clear() }
            } message: {
                Text("This permanently removes encrypted task history and all queued prompts from this Mac. It does not stop an active task or undo actions already completed in other apps; an active task may lose its saved recovery record.")
            }
            .confirmationDialog(
                "Resume this task from the beginning?",
                isPresented: Binding(
                    get: { resumeCandidate != nil },
                    set: { if !$0 { resumeCandidate = nil } }
                ),
                titleVisibility: .visible
            ) {
                if let record = resumeCandidate {
                    Button("Resume from Start") {
                        store.requestResumeFromStart(record)
                        resumeCandidate = nil
                    }
                }
                Button("Cancel", role: .cancel) { resumeCandidate = nil }
            } message: {
                if let record = resumeCandidate {
                    Text("The task will be submitted again using this saved prompt:\n\n\(record.resumePrompt.flatMap { $0.isEmpty ? nil : $0 } ?? record.title)\n\nOnly tasks that were interrupted before any tool execution or approval can be resumed this way. Review the request before continuing.")
                }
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
