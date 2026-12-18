import Foundation
import SwiftUI
import YouAICore

@MainActor
final class TaskHistoryStore: ObservableObject {
    static let shared = TaskHistoryStore()
    @Published private(set) var records: [TaskHistoryRecord] = []
    private let fileManager = FileManager.default
    private let maximumRecords = 100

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

    private func load() {
        guard let data = try? Data(contentsOf: storageURL),
              let decoded = try? JSONDecoder().decode([TaskHistoryRecord].self, from: data) else { return }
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
            let data = try JSONEncoder().encode(records)
            try data.write(to: storageURL, options: .atomic)
            try fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: storageURL.path)
        } catch {
            NSLog("YouAI task history could not be saved: %@", error.localizedDescription)
        }
    }

    private static func safeTitle(_ title: String) -> String {
        let normalized = title.replacingOccurrences(of: "\\n", with: " ")
            .replacingOccurrences(of: "\\r", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return String(normalized.prefix(120))
    }
}

struct TaskHistorySection: View {
    @StateObject private var store = TaskHistoryStore.shared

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
            Text("History is stored locally. Tasks interrupted by quitting or a crash are marked Interrupted and are never automatically replayed.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func label(for status: TaskHistoryStatus) -> String {
        switch status {
        case .planning: "Planning"
        case .awaitingApproval: "Needs approval"
        case .executing: "Running"
        case .succeeded: "Completed"
        case .failed: "Failed"
        case .cancelled: "Stopped"
        case .interrupted: "Interrupted"
        }
    }

    private func color(for status: TaskHistoryStatus) -> Color {
        switch status {
        case .succeeded: .green
        case .failed, .interrupted: .red
        case .awaitingApproval: .orange
        default: .secondary
        }
    }
}
