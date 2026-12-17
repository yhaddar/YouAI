import AppKit
import Foundation
import YouAICore

struct PendingLocalAction: Identifiable {
    let id: String
    let call: ProviderToolCall
    let proposal: ActionProposal
    let summary: String
}

enum LocalToolError: LocalizedError {
    case unknownTool(String)
    case invalidArguments
    case invalidBundleIdentifier
    case applicationNotFound(String)
    case invalidURL
    case folderNotSelected
    case userCancelled
    case fileNotFound
    case fileOutsideAuthorizedFolder

    var errorDescription: String? {
        switch self {
        case let .unknownTool(name): return "Unsupported local tool: \(name)"
        case .invalidArguments: return "The model supplied invalid tool arguments."
        case .invalidBundleIdentifier: return "The application bundle identifier is invalid."
        case let .applicationNotFound(id): return "No installed application was found for \(id)."
        case .invalidURL: return "Only valid HTTP and HTTPS URLs can be opened."
        case .folderNotSelected: return "Select a folder before searching its files."
        case .userCancelled: return "The folder selection was cancelled."
        case .fileNotFound: return "The requested file no longer exists."
        case .fileOutsideAuthorizedFolder: return "The requested file is outside the folder you selected."
        }
    }
}

@MainActor
final class LocalToolExecutor {
    private struct LaunchApplicationArguments: Decodable {
        let bundle_identifier: String
    }
    private struct OpenURLArguments: Decodable {
        let url: String
    }
    private struct SearchFilesArguments: Decodable {
        let query: String
    }
    private struct OpenFileArguments: Decodable {
        let file_id: String
    }
    private struct SearchResult: Encodable {
        let id: String
        let name: String
        let isDirectory: Bool
    }

    private var authorizedFolderURL: URL?
    private var selectedFiles: [String: URL] = [:]

    func prepare(_ call: ProviderToolCall) throws -> PendingLocalAction {
        switch call.function.name {
        case "launch_application":
            let args = try decode(LaunchApplicationArguments.self, from: call.function.arguments)
            guard args.bundle_identifier.range(of: #"^[A-Za-z0-9.-]+$"#, options: .regularExpression) != nil else {
                throw LocalToolError.invalidBundleIdentifier
            }
            guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: args.bundle_identifier) else {
                throw LocalToolError.applicationNotFound(args.bundle_identifier)
            }
            let appName = appURL.deletingPathExtension().lastPathComponent
            let proposal = ActionProposal(toolID: call.function.name, summary: "Launch \(appName)", risk: .localMutation)
            return PendingLocalAction(id: call.id, call: call, proposal: proposal, summary: "Launch \(appName) (\(args.bundle_identifier))")

        case "open_url":
            let args = try decode(OpenURLArguments.self, from: call.function.arguments)
            guard let components = URLComponents(string: args.url),
                  ["http", "https"].contains(components.scheme?.lowercased() ?? ""),
                  let host = components.host,
                  components.user == nil,
                  components.password == nil,
                  let url = components.url else {
                throw LocalToolError.invalidURL
            }
            let proposal = ActionProposal(toolID: call.function.name, summary: "Open \(host) in your default browser", risk: .externalSideEffect)
            return PendingLocalAction(id: call.id, call: call, proposal: proposal, summary: "Open \(url.absoluteString) in your default browser")

        case "select_folder":
            let proposal = ActionProposal(toolID: call.function.name, summary: "Choose a folder that YouAI may search", risk: .readOnly, requiresExplicitApproval: true)
            return PendingLocalAction(id: call.id, call: call, proposal: proposal, summary: "Choose a folder. YouAI will search filenames only inside it. Matching filenames (not file contents or full paths) are sent to FreeLLMAPI to answer your request.")

        case "search_files":
            _ = try decode(SearchFilesArguments.self, from: call.function.arguments)
            guard authorizedFolderURL != nil else { throw LocalToolError.folderNotSelected }
            let proposal = ActionProposal(toolID: call.function.name, summary: "Search filenames in your selected folder", risk: .readOnly)
            return PendingLocalAction(id: call.id, call: call, proposal: proposal, summary: "Search filenames in the folder you selected")

        case "open_file":
            let args = try decode(OpenFileArguments.self, from: call.function.arguments)
            guard let root = authorizedFolderURL else { throw LocalToolError.folderNotSelected }
            guard let url = selectedFiles[args.file_id] else { throw LocalToolError.fileNotFound }
            guard FileScopePolicy.isWithinAuthorizedRoot(candidate: url, root: root) else {
                throw LocalToolError.fileOutsideAuthorizedFolder
            }
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), !isDirectory.boolValue else {
                throw LocalToolError.fileNotFound
            }
            let proposal = ActionProposal(toolID: call.function.name, summary: "Open a file from your selected folder", risk: .localMutation)
            return PendingLocalAction(id: call.id, call: call, proposal: proposal, summary: "Open \(url.lastPathComponent)")

        default:
            throw LocalToolError.unknownTool(call.function.name)
        }
    }

    func execute(_ action: PendingLocalAction) async throws -> String {
        switch action.call.function.name {
        case "launch_application":
            let args = try decode(LaunchApplicationArguments.self, from: action.call.function.arguments)
            guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: args.bundle_identifier) else {
                throw LocalToolError.applicationNotFound(args.bundle_identifier)
            }
            return try await withCheckedThrowingContinuation { continuation in
                NSWorkspace.shared.openApplication(at: appURL, configuration: NSWorkspace.OpenConfiguration()) { app, error in
                    if let error {
                        continuation.resume(throwing: error)
                    } else {
                        continuation.resume(returning: "Launched \(app?.localizedName ?? args.bundle_identifier).")
                    }
                }
            }

        case "open_url":
            let args = try decode(OpenURLArguments.self, from: action.call.function.arguments)
            guard let url = URL(string: args.url),
                  ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
                  url.host != nil else {
                throw LocalToolError.invalidURL
            }
            guard NSWorkspace.shared.open(url) else { throw LocalToolError.invalidURL }
            return "Opened \(url.host ?? "the requested website") in the default browser."

        case "select_folder":
            // Revoke the previous in-memory scope before asking for a replacement.
            authorizedFolderURL = nil
            selectedFiles.removeAll()
            let panel = NSOpenPanel()
            panel.title = "Choose a folder for YouAI file search"
            panel.prompt = "Allow Folder Access"
            panel.canChooseFiles = false
            panel.canChooseDirectories = true
            panel.allowsMultipleSelection = false
            panel.canCreateDirectories = false
            guard panel.runModal() == .OK, let selectedURL = panel.url else {
                throw LocalToolError.userCancelled
            }
            authorizedFolderURL = selectedURL.resolvingSymlinksInPath().standardizedFileURL
            selectedFiles.removeAll()
            return "Folder access granted for this YouAI session: \(selectedURL.lastPathComponent). YouAI can search filenames inside this folder only."

        case "search_files":
            let args = try decode(SearchFilesArguments.self, from: action.call.function.arguments)
            guard let root = authorizedFolderURL else { throw LocalToolError.folderNotSelected }
            let query = args.query.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !query.isEmpty else { throw LocalToolError.invalidArguments }

            let enumerator = FileManager.default.enumerator(
                at: root,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            )
            var matches: [SearchResult] = []
            selectedFiles.removeAll()
            var inspected = 0
            while let candidate = enumerator?.nextObject() as? URL, inspected < 5_000, matches.count < 25 {
                inspected += 1
                let resolvedCandidate = candidate.resolvingSymlinksInPath().standardizedFileURL
                guard FileScopePolicy.isWithinAuthorizedRoot(candidate: resolvedCandidate, root: root),
                      candidate.lastPathComponent.localizedCaseInsensitiveContains(query) else { continue }
                let values = try? candidate.resourceValues(forKeys: [.isDirectoryKey])
                let id = UUID().uuidString
                selectedFiles[id] = resolvedCandidate
                matches.append(SearchResult(id: id, name: candidate.lastPathComponent, isDirectory: values?.isDirectory ?? false))
            }
            let data = try JSONEncoder().encode(matches)
            let json = String(data: data, encoding: .utf8) ?? "[]"
            return "Searched up to \(inspected) items. Matching files/folders (maximum 25): \(json)"

        case "open_file":
            let args = try decode(OpenFileArguments.self, from: action.call.function.arguments)
            guard let root = authorizedFolderURL else { throw LocalToolError.folderNotSelected }
            guard let selectedURL = selectedFiles[args.file_id] else { throw LocalToolError.fileNotFound }
            let url = selectedURL.resolvingSymlinksInPath().standardizedFileURL
            guard FileScopePolicy.isWithinAuthorizedRoot(candidate: url, root: root) else {
                throw LocalToolError.fileOutsideAuthorizedFolder
            }
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), !isDirectory.boolValue else {
                throw LocalToolError.fileNotFound
            }
            guard NSWorkspace.shared.open(url) else { throw LocalToolError.fileNotFound }
            return "Opened \(url.lastPathComponent)."

        default:
            throw LocalToolError.unknownTool(action.call.function.name)
        }
    }

    private func decode<T: Decodable>(_ type: T.Type, from string: String) throws -> T {
        guard let data = string.data(using: .utf8) else { throw LocalToolError.invalidArguments }
        return try JSONDecoder().decode(type, from: data)
    }
}
