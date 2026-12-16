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

    var errorDescription: String? {
        switch self {
        case let .unknownTool(name): return "Unsupported local tool: \(name)"
        case .invalidArguments: return "The model supplied invalid tool arguments."
        case .invalidBundleIdentifier: return "The application bundle identifier is invalid."
        case let .applicationNotFound(id): return "No installed application was found for \(id)."
        case .invalidURL: return "Only valid HTTP and HTTPS URLs can be opened."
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
            let proposal = ActionProposal(
                toolID: call.function.name,
                summary: "Launch \(appName)",
                risk: .localMutation
            )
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
            let proposal = ActionProposal(
                toolID: call.function.name,
                summary: "Open \(host) in your default browser",
                risk: .externalSideEffect
            )
            return PendingLocalAction(id: call.id, call: call, proposal: proposal, summary: "Open \(url.absoluteString) in your default browser")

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
            guard NSWorkspace.shared.open(url) else {
                throw LocalToolError.invalidURL
            }
            return "Opened \(url.host ?? "the requested website") in the default browser."

        default:
            throw LocalToolError.unknownTool(action.call.function.name)
        }
    }

    private func decode<T: Decodable>(_ type: T.Type, from string: String) throws -> T {
        guard let data = string.data(using: .utf8) else { throw LocalToolError.invalidArguments }
        return try JSONDecoder().decode(type, from: data)
    }
}
