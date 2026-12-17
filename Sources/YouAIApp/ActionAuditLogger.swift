import AppKit
import Foundation

@MainActor
final class ActionAuditLogger {
    static let shared = ActionAuditLogger()

    private struct Entry: Encodable {
        let timestamp: String
        let tool: String
        let outcome: String
    }

    private let fileManager = FileManager.default

    private var logURL: URL {
        let support = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
        return support
            .appendingPathComponent("YouAI", isDirectory: true)
            .appendingPathComponent("Activity", isDirectory: true)
            .appendingPathComponent("agent-actions.jsonl", isDirectory: false)
    }

    func record(tool: String, outcome: String) {
        let safeTool = tool.range(of: #"^[A-Za-z0-9_]{1,64}$"#, options: .regularExpression) != nil
            ? tool
            : "unknown_tool"
        let allowedOutcomes = ["approved", "rejected", "completed", "failed", "cancelled", "blocked"]
        let safeOutcome = allowedOutcomes.contains(outcome) ? outcome : "blocked"
        let formatter = ISO8601DateFormatter()
        let entry = Entry(timestamp: formatter.string(from: Date()), tool: safeTool, outcome: safeOutcome)

        do {
            let directory = logURL.deletingLastPathComponent()
            try fileManager.createDirectory(
                at: directory,
                withIntermediateDirectories: true,
                attributes: [.posixPermissions: 0o700]
            )
            try fileManager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: directory.path)
            if !fileManager.fileExists(atPath: logURL.path) {
                guard fileManager.createFile(atPath: logURL.path, contents: nil, attributes: [.posixPermissions: 0o600]) else {
                    throw NSError(domain: "YouAI.ActionAuditLogger", code: 1, userInfo: [NSLocalizedDescriptionKey: "Could not create the local audit log."])
                }
            }
            try fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: logURL.path)
            var data = try JSONEncoder().encode(entry)
            data.append(0x0A)
            let handle = try FileHandle(forWritingTo: logURL)
            defer { try? handle.close() }
            try handle.seekToEnd()
            try handle.write(contentsOf: data)
        } catch {
            // Audit logging must never block the user's requested action.
        }
    }

    func revealInFinder() {
        let directory = logURL.deletingLastPathComponent()
        if fileManager.fileExists(atPath: logURL.path) {
            NSWorkspace.shared.activateFileViewerSelecting([logURL])
        } else {
            NSWorkspace.shared.open(directory)
        }
    }
}
