import AppKit
import PDFKit
import Foundation
import YouAICore

private struct FileSearchMatch: Sendable {
    let url: URL
    let isDirectory: Bool
}

@MainActor
struct PendingLocalAction: Identifiable {
    let id: String
    let call: ProviderToolCall
    let proposal: ActionProposal
    let summary: String
    let previewImage: NSImage?
    let previewDescription: String?

    init(id: String, call: ProviderToolCall, proposal: ActionProposal, summary: String, previewImage: NSImage? = nil, previewDescription: String? = nil) {
        self.id = id
        self.call = call
        self.proposal = proposal
        self.summary = summary
        self.previewImage = previewImage
        self.previewDescription = previewDescription
    }
}

enum TaskCompletionResultAction {
    case openURL(URL)
    case revealFile(URL, authorizedRoot: URL)
}

enum LocalToolError: LocalizedError {
    case unknownTool(String)
    case invalidArguments
    case invalidBundleIdentifier
    case applicationNotFound(String)
    case applicationCouldNotQuit(String)
    case applicationCouldNotLaunch(String)
    case sendActionRequiresDedicatedFlow
    case invalidURL
    case folderNotSelected
    case folderAccessDenied(String)
    case userCancelled
    case fileNotFound
    case fileOutsideAuthorizedFolder

    var errorDescription: String? {
        switch self {
        case let .unknownTool(name): return "Unsupported local tool: \(name)"
        case .invalidArguments: return "The model supplied invalid tool arguments."
        case .invalidBundleIdentifier: return "The application bundle identifier is invalid."
        case let .applicationNotFound(id): return "No installed application was found for \(id)."
        case let .applicationCouldNotQuit(name): return "Could not request a graceful quit from \(name)."
        case let .applicationCouldNotLaunch(name): return "macOS did not return a running application for \(name); launch success could not be verified."
        case .sendActionRequiresDedicatedFlow: return "This control may trigger an external side effect. YouAI blocks generic clicks on send, share, publish, forward, attach, upload, call, pay, purchase, book, reserve, confirm, subscribe and submit controls. Paste controls in WhatsApp are also blocked until a dedicated attachment workflow can show the exact recipient, message and file for final approval."
        case .invalidURL: return "Only valid HTTP and HTTPS URLs can be opened."
        case .folderNotSelected: return "The Downloads folder is unavailable. Grant this app access to Downloads in macOS Privacy & Security, or choose another folder."
        case let .folderAccessDenied(name): return "macOS denied access to “\(name)”. Grant this app access to the folder in System Settings → Privacy & Security → Files and Folders, then try again."
        case .userCancelled: return "The folder selection was cancelled."
        case .fileNotFound: return "The requested file no longer exists."
        case .fileOutsideAuthorizedFolder: return "The requested file is outside the folder you selected."
        }
    }
}

@MainActor
final class LocalToolExecutor {
    private struct FindApplicationsArguments: Decodable {
        let query: String
    }
    private struct InspectRunningAppArguments: Decodable {
        let bundle_identifier: String
    }
    private struct SearchContactsArguments: Decodable {
        let query: String
    }
    private struct PlaceCallArguments: Decodable {
        let contact_id: String
        let phone_index: Int
    }
    private struct WhatsAppMessageArguments: Decodable {
        let contact_id: String
        let phone_index: Int
        let recipient: String
        let message: String
    }
    private struct WhatsAppAttachmentArguments: Decodable {
        let contact_id: String
        let phone_index: Int
        let recipient: String
        let file_id: String
        let caption: String?
    }
    private struct PreparedWhatsAppAttachment {
        let recipient: String
        let selectedContactName: String
        let recipientPhoneSuffix: String?
        let fileID: String
        let fileURL: URL
        let fileSize: Int
        let modificationDate: Date?
        let caption: String
        var approval: WhatsAppAttachmentApproval
    }
    private struct QuitApplicationArguments: Decodable {
        let bundle_identifier: String
    }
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
    private struct ReadFileTextArguments: Decodable {
        let file_id: String
    }
    private struct CopyFileToClipboardArguments: Decodable {
        let file_id: String
    }
    private struct KeyboardShortcutArguments: Decodable {
        let shortcut: String
        let reason: String
    }
    private struct ElementIDArguments: Decodable {
        let element_id: String
        let reason: String
    }
    private struct SetAccessibilityTextArguments: Decodable {
        let element_id: String
        let text: String
        let reason: String
    }
    private struct SearchResult: Encodable {
        let id: String
        let name: String
        let isDirectory: Bool
    }
    private struct ApplicationSearchResult: Encodable {
        let name: String
        let bundleIdentifier: String
    }
    private struct RunningApplicationResult: Encodable {
        let name: String
        let bundleIdentifier: String
        let isActive: Bool
    }

    private var authorizedFolderURL: URL?
    private var selectedFiles: [String: URL] = [:]
    private var completionResultAction: TaskCompletionResultAction?
    private var preparedWhatsAppAttachments: [String: PreparedWhatsAppAttachment] = [:]

    func takeCompletionResultAction() -> TaskCompletionResultAction? {
        defer { completionResultAction = nil }
        return completionResultAction
    }

    func clearCompletionResultAction() {
        completionResultAction = nil
    }

    init() {
        // Downloads is the default search scope. macOS may show its own privacy
        // prompt the first time this app accesses the protected folder.
        authorizedFolderURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)
            .first?.standardizedFileURL
    }
    private let accessibility = MacAccessibilityService()
    private let contacts = ContactsDirectory()

    func prepare(_ call: ProviderToolCall) async throws -> PendingLocalAction {
        switch call.function.name {
        case "list_running_applications":
            let proposal = ActionProposal(
                toolID: call.function.name,
                summary: "List currently running applications",
                risk: .readOnly
            )
            return PendingLocalAction(id: call.id, call: call, proposal: proposal, summary: "List running app names and bundle identifiers only.")

        case "search_contacts":
            let args = try decode(SearchContactsArguments.self, from: call.function.arguments)
            let query = args.query.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !query.isEmpty, query.count <= 100 else { throw LocalToolError.invalidArguments }
            let proposal = ActionProposal(
                toolID: call.function.name,
                summary: "Search the user's Contacts for a requested person",
                risk: .readOnly
            )
            return PendingLocalAction(
                id: call.id,
                call: call,
                proposal: proposal,
                summary: "Search Contacts for “\(query)”. YouAI returns matching names and phone labels with only the last four digits; full phone numbers remain on this Mac until a call is explicitly approved."
            )

        case "place_call":
            let args = try decode(PlaceCallArguments.self, from: call.function.arguments)
            let target = try await contacts.callTarget(contactID: args.contact_id, phoneIndex: args.phone_index, approvalID: call.id)
            let proposal = ActionProposal(
                toolID: call.function.name,
                summary: "Place an outgoing call to \(target.contactName)",
                risk: .externalSideEffect
            )
            return PendingLocalAction(
                id: call.id,
                call: call,
                proposal: proposal,
                summary: "After you approve, ask macOS to start a call to \(target.contactName) (\(target.phoneLabel)) at the exact number \(target.phoneNumber). The configured calling app may open. Approval does not mean the call has connected."
            )

        case "quit_application":
            let args = try decode(QuitApplicationArguments.self, from: call.function.arguments)
            guard args.bundle_identifier.range(of: #"^[A-Za-z0-9.-]+$"#, options: .regularExpression) != nil,
                  let application = NSWorkspace.shared.runningApplications.first(where: { $0.bundleIdentifier == args.bundle_identifier && $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }) else {
                throw LocalToolError.applicationNotFound(args.bundle_identifier)
            }
            let name = application.localizedName ?? args.bundle_identifier
            let proposal = ActionProposal(
                toolID: call.function.name,
                summary: "Ask \(name) to quit",
                risk: .destructive
            )
            return PendingLocalAction(
                id: call.id,
                call: call,
                proposal: proposal,
                summary: "Send a graceful quit request to \(name). Unsaved work may trigger an app prompt; YouAI will not force-quit the app or discard unsaved changes."
            )

        case "find_installed_applications":
            let args = try decode(FindApplicationsArguments.self, from: call.function.arguments)
            let query = args.query.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !query.isEmpty, query.count <= 100 else { throw LocalToolError.invalidArguments }
            let proposal = ActionProposal(
                toolID: call.function.name,
                summary: "Find installed apps matching “\(query)”",
                risk: .readOnly
            )
            return PendingLocalAction(id: call.id, call: call, proposal: proposal, summary: "Search common Applications folders for app names matching “\(query)”. Only app names and bundle identifiers are returned.")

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
            let proposal = ActionProposal(toolID: call.function.name, summary: "Open \(host) in your default browser", risk: .localMutation)
            return PendingLocalAction(id: call.id, call: call, proposal: proposal, summary: "Open \(url.absoluteString) in your default browser")

        case "select_folder":
            let proposal = ActionProposal(toolID: call.function.name, summary: "Choose a folder that YouAI may search", risk: .readOnly, requiresExplicitApproval: true)
            return PendingLocalAction(id: call.id, call: call, proposal: proposal, summary: "Choose a folder. YouAI will search filenames only inside it. Matching filenames (not file contents or full paths) are sent to the configured AI provider to answer your request.")

        case "search_files":
            _ = try decode(SearchFilesArguments.self, from: call.function.arguments)
            guard authorizedFolderURL != nil else { throw LocalToolError.folderNotSelected }
            let proposal = ActionProposal(toolID: call.function.name, summary: "Search filenames in Downloads or the selected folder", risk: .readOnly)
            return PendingLocalAction(id: call.id, call: call, proposal: proposal, summary: "Search filenames in Downloads (the default scope), or in the custom folder you selected")

        case "inspect_running_app":
            let args = try decode(InspectRunningAppArguments.self, from: call.function.arguments)
            guard args.bundle_identifier.range(of: #"^[A-Za-z0-9.-]+$"#, options: .regularExpression) != nil,
                  let application = NSWorkspace.shared.runningApplications.first(where: {
                      $0.bundleIdentifier == args.bundle_identifier && !$0.isTerminated
                  }) else {
                throw LocalToolError.applicationNotFound(args.bundle_identifier)
            }
            let appName = application.localizedName ?? args.bundle_identifier
            let proposal = ActionProposal(
                toolID: call.function.name,
                summary: "Inspect \(appName) for the current task",
                risk: .readOnly
            )
            return PendingLocalAction(
                id: call.id,
                call: call,
                proposal: proposal,
                summary: "Inspect \(appName) directly without opening an app picker. Only visible control labels and roles are read; this minimal UI metadata is sent to the configured AI provider."
            )

        case "click_accessibility_element":
            let args = try decode(ElementIDArguments.self, from: call.function.arguments)
            let reason = args.reason.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !reason.isEmpty, reason.count <= 500 else { throw LocalToolError.invalidArguments }
            let details = try accessibility.details(for: args.element_id)
            guard !WhatsAppInteractionPolicy.shouldBlockClick(
                isWhatsAppContext: accessibility.isWhatsAppContext,
                role: details.role,
                label: details.label
            ) else {
                throw LocalToolError.sendActionRequiresDedicatedFlow
            }
            let isDestructive = SendControlPolicy.isDestructiveControlLabel(details.label)
            let proposal = ActionProposal(
                toolID: call.function.name,
                summary: isDestructive
                    ? "Confirm a destructive control in \(details.applicationName)"
                    : "Click a control in \(details.applicationName)",
                risk: isDestructive ? .destructive : .localMutation
            )
            return PendingLocalAction(
                id: call.id,
                call: call,
                proposal: proposal,
                summary: "Click “\(details.label)” (\(details.role)) in \(details.applicationName). Intended effect: \(reason)"
            )

        case "set_accessibility_text":
            let args = try decode(SetAccessibilityTextArguments.self, from: call.function.arguments)
            let reason = args.reason.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !args.text.isEmpty, args.text.count <= 4_000, !reason.isEmpty, reason.count <= 500 else {
                throw LocalToolError.invalidArguments
            }
            let details = try accessibility.details(for: args.element_id, requireTextField: true)
            let proposal = ActionProposal(toolID: call.function.name, summary: "Enter text in \(details.applicationName)", risk: .localMutation)
            return PendingLocalAction(
                id: call.id,
                call: call,
                proposal: proposal,
                summary: "Enter this exact text in the “\(details.label)” field in \(details.applicationName). Purpose: \(reason)\nText:\n\(args.text)"
            )

        case "copy_file_to_clipboard":
            let args = try decode(CopyFileToClipboardArguments.self, from: call.function.arguments)
            guard let root = authorizedFolderURL,
                  let selectedURL = selectedFiles[args.file_id] else {
                throw LocalToolError.fileNotFound
            }
            let url = selectedURL.resolvingSymlinksInPath().standardizedFileURL
            guard FileScopePolicy.isWithinAuthorizedRoot(candidate: url, root: root) else {
                throw LocalToolError.fileOutsideAuthorizedFolder
            }
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), !isDirectory.boolValue else {
                throw LocalToolError.fileNotFound
            }
            let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
            let fileSize = (attributes[.size] as? NSNumber)?.int64Value ?? 0
            let formattedSize = ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .file)
            let proposal = ActionProposal(
                toolID: call.function.name,
                summary: "Copy a selected file reference to the clipboard",
                risk: .localMutation,
                requiresExplicitApproval: true
            )
            return PendingLocalAction(
                id: call.id,
                call: call,
                proposal: proposal,
                summary: "Copy “\(url.lastPathComponent)” (\(formattedSize)) to the clipboard. The clipboard will contain a local file reference, not upload the file. Any app you paste into may access that file."
            )

        case "press_keyboard_shortcut":
            let args = try decode(KeyboardShortcutArguments.self, from: call.function.arguments)
            let allowedShortcuts = ["tab", "escape", "command+a", "command+v"]
            let reason = args.reason.trimmingCharacters(in: .whitespacesAndNewlines)
            guard allowedShortcuts.contains(args.shortcut), !reason.isEmpty, reason.count <= 500 else {
                throw LocalToolError.invalidArguments
            }
            guard !(args.shortcut == "command+v" && accessibility.isWhatsAppContext) else {
                throw LocalToolError.sendActionRequiresDedicatedFlow
            }
            let proposal = ActionProposal(
                toolID: call.function.name,
                summary: "Send a routine allowlisted keyboard shortcut to the selected app",
                risk: .localMutation
            )
            return PendingLocalAction(
                id: call.id,
                call: call,
                proposal: proposal,
                summary: "Press “\(args.shortcut)” in the app selected during the latest Accessibility inspection. Intended effect: \(reason). macOS will receive the keystroke; YouAI cannot guarantee the app's response."
            )

        case "read_file_text":
            let args = try decode(ReadFileTextArguments.self, from: call.function.arguments)
            guard let root = authorizedFolderURL else { throw LocalToolError.folderNotSelected }
            guard let url = selectedFiles[args.file_id],
                  FileScopePolicy.isWithinAuthorizedRoot(candidate: url, root: root) else {
                throw LocalToolError.fileNotFound
            }
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), !isDirectory.boolValue else {
                throw LocalToolError.fileNotFound
            }
            let ext = url.pathExtension.lowercased()
            guard ["txt", "md", "csv", "json", "log", "yaml", "yml", "xml", "pdf"].contains(ext) else {
                throw LocalToolError.invalidArguments
            }
            let proposal = ActionProposal(
                toolID: call.function.name,
                summary: "Read file contents and send them to the configured AI provider",
                risk: .externalSideEffect
            )
            return PendingLocalAction(
                id: call.id,
                call: call,
                proposal: proposal,
                summary: "Read “\(url.lastPathComponent)” and send its extracted text to the configured provider so it can answer your request. This may disclose private document content."
            )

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

        case "prepare_whatsapp_message":
            let args = try decode(WhatsAppMessageArguments.self, from: call.function.arguments)
            guard args.contact_id.count <= 160,
                  args.recipient == args.recipient.trimmingCharacters(in: .whitespacesAndNewlines),
                  !args.recipient.isEmpty, args.recipient.count <= 160 else {
                throw LocalToolError.invalidArguments
            }
            let selectedContact = try await contacts.whatsAppTarget(
                contactID: args.contact_id,
                phoneIndex: args.phone_index
            )
            let phoneSuffix = String(selectedContact.phoneNumber.filter(\.isNumber).suffix(4))
            guard phoneSuffix.count == 4 else { throw ContactsDirectoryError.invalidPhoneNumber }
            let staged = try accessibility.stageWhatsAppMessage(
                recipient: args.recipient,
                phoneSuffix: phoneSuffix,
                message: args.message,
                approvalID: call.id
            )
            let proposal = ActionProposal(
                toolID: call.function.name,
                summary: "Send an exact WhatsApp message to \(selectedContact.contactName)",
                risk: .externalSideEffect
            )
            return PendingLocalAction(
                id: call.id,
                call: call,
                proposal: proposal,
                summary: "\(staged)\n\nSelected Contacts entry: \(selectedContact.contactName) (\(selectedContact.phoneLabel), ending in \(phoneSuffix))\nWhatsApp conversation: \(args.recipient)\n\nExact message:\n\(args.message)\n\nApproving sends this exact message once to the selected contact's verified number. If WhatsApp does not confirm it, YouAI will not retry automatically."
            )

        case "prepare_whatsapp_attachment":
            let args = try decode(WhatsAppAttachmentArguments.self, from: call.function.arguments)
            let caption = args.caption ?? ""
            guard args.contact_id.count <= 160,
                  args.recipient == args.recipient.trimmingCharacters(in: .whitespacesAndNewlines),
                  !args.recipient.isEmpty, args.recipient.count <= 160,
                  !caption.contains("\0"), caption.count <= 1_000,
                  let root = authorizedFolderURL,
                  let selectedURL = selectedFiles[args.file_id] else {
                throw LocalToolError.fileNotFound
            }
            let selectedContact = try await contacts.whatsAppTarget(
                contactID: args.contact_id,
                phoneIndex: args.phone_index
            )
            let phoneSuffix = String(selectedContact.phoneNumber.filter(\.isNumber).suffix(4))
            guard phoneSuffix.count == 4 else { throw ContactsDirectoryError.invalidPhoneNumber }
            let fileURL = selectedURL.resolvingSymlinksInPath().standardizedFileURL
            guard FileScopePolicy.isWithinAuthorizedRoot(candidate: fileURL, root: root) else {
                throw LocalToolError.fileOutsideAuthorizedFolder
            }
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: fileURL.path, isDirectory: &isDirectory),
                  !isDirectory.boolValue else {
                throw LocalToolError.fileNotFound
            }
            let attributes = try FileManager.default.attributesOfItem(atPath: fileURL.path)
            let fileSize = (attributes[.size] as? NSNumber)?.intValue ?? 0
            guard fileSize > 0, fileSize <= 100 * 1_024 * 1_024 else {
                throw LocalToolError.invalidArguments
            }
            let conversationCheck = try accessibility.verifySelectedWhatsAppConversation(recipient: args.recipient, phoneSuffix: phoneSuffix)
            let approval = WhatsAppAttachmentApproval(
                approvalID: call.id,
                recipient: args.recipient,
                recipientPhoneSuffix: phoneSuffix,
                fileID: args.file_id,
                caption: caption
            )
            preparedWhatsAppAttachments[call.id] = PreparedWhatsAppAttachment(
                recipient: args.recipient,
                selectedContactName: selectedContact.contactName,
                recipientPhoneSuffix: phoneSuffix,
                fileID: args.file_id,
                fileURL: fileURL,
                fileSize: fileSize,
                modificationDate: attributes[.modificationDate] as? Date,
                caption: caption,
                approval: approval
            )
            let formattedSize = ByteCountFormatter.string(fromByteCount: Int64(fileSize), countStyle: .file)
            let fileType = fileURL.pathExtension.isEmpty ? "File" : fileURL.pathExtension.uppercased()
            let preview = makeWhatsAppAttachmentPreview(for: fileURL)
            let proposal = ActionProposal(
                toolID: call.function.name,
                summary: "Send the selected attachment to \(args.recipient)",
                risk: .externalSideEffect
            )
            return PendingLocalAction(
                id: call.id,
                call: call,
                proposal: proposal,
                summary: "\(conversationCheck)\n\nSelected Contacts entry: \(selectedContact.contactName) (\(selectedContact.phoneLabel), ending in \(phoneSuffix))\nWhatsApp conversation: \(args.recipient)\nFile: \(fileURL.lastPathComponent)\nType: \(fileType)\nSize: \(formattedSize)\nCaption: \(caption.isEmpty ? "(none)" : caption)\n\nWhatsApp will be brought to the foreground to stage this attachment; this may interrupt the current app focus. Final approval sends this exact file and caption once. The clipboard is restored if it has not changed in the meantime. If WhatsApp cannot verify the preview or sent result, YouAI will not retry automatically.",
                previewImage: preview,
                previewDescription: "\(fileType) · \(formattedSize) · \(fileURL.lastPathComponent)"
            )

        default:
            throw LocalToolError.unknownTool(call.function.name)
        }
    }

    func discard(_ action: PendingLocalAction) {
        switch action.call.function.name {
        case "place_call":
            contacts.discardPreparedCall(approvalID: action.call.id)
        case "prepare_whatsapp_message":
            accessibility.discardPreparedWhatsAppMessage(approvalID: action.call.id)
        case "prepare_whatsapp_attachment":
            preparedWhatsAppAttachments.removeValue(forKey: action.call.id)
        default:
            break
        }
    }

    func execute(_ action: PendingLocalAction) async throws -> String {
        switch action.call.function.name {
        case "search_contacts":
            let args = try decode(SearchContactsArguments.self, from: action.call.function.arguments)
            return try await contacts.search(query: args.query)

        case "place_call":
            _ = try decode(PlaceCallArguments.self, from: action.call.function.arguments)
            return try await contacts.requestCall(approvalID: action.call.id)

        case "prepare_whatsapp_message":
            _ = try decode(WhatsAppMessageArguments.self, from: action.call.function.arguments)
            return try await accessibility.sendPreparedWhatsAppMessage(approvalID: action.call.id)

        case "prepare_whatsapp_attachment":
            let args = try decode(WhatsAppAttachmentArguments.self, from: action.call.function.arguments)
            guard let prepared = preparedWhatsAppAttachments.removeValue(forKey: action.call.id),
                  let root = authorizedFolderURL,
                  let currentURL = selectedFiles[args.file_id]?.resolvingSymlinksInPath().standardizedFileURL,
                  currentURL == prepared.fileURL,
                  FileScopePolicy.isWithinAuthorizedRoot(candidate: currentURL, root: root) else {
                throw LocalToolError.fileNotFound
            }
            let currentAttributes = try FileManager.default.attributesOfItem(atPath: currentURL.path)
            let currentSize = (currentAttributes[.size] as? NSNumber)?.intValue ?? -1
            let currentModificationDate = currentAttributes[.modificationDate] as? Date
            guard currentSize == prepared.fileSize, currentModificationDate == prepared.modificationDate else {
                throw LocalToolError.fileNotFound
            }
            var approval = prepared.approval
            let caption = args.caption ?? ""
            guard approval.consume(
                approvalID: action.call.id,
                recipient: args.recipient,
                recipientPhoneSuffix: prepared.recipientPhoneSuffix,
                fileID: args.file_id,
                caption: caption
            ) else {
                throw AccessibilityServiceError.whatsappApprovalExpired
            }
            return try await accessibility.sendWhatsAppAttachment(
                recipient: prepared.recipient,
                phoneSuffix: prepared.recipientPhoneSuffix,
                fileURL: prepared.fileURL,
                caption: prepared.caption
            )

        case "list_running_applications":
            let applications = NSWorkspace.shared.runningApplications
                .filter { $0.activationPolicy == .regular && $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }
                .compactMap { app -> RunningApplicationResult? in
                    guard let name = app.localizedName, let bundleIdentifier = app.bundleIdentifier else { return nil }
                    return RunningApplicationResult(name: name, bundleIdentifier: bundleIdentifier, isActive: app.isActive)
                }
                .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            let data = try JSONEncoder().encode(applications)
            return "Running applications: \(String(data: data, encoding: .utf8) ?? "[]")"

        case "quit_application":
            let args = try decode(QuitApplicationArguments.self, from: action.call.function.arguments)
            guard let application = NSWorkspace.shared.runningApplications.first(where: {
                $0.bundleIdentifier == args.bundle_identifier &&
                $0.processIdentifier != ProcessInfo.processInfo.processIdentifier
            }) else {
                throw LocalToolError.applicationNotFound(args.bundle_identifier)
            }
            let name = application.localizedName ?? args.bundle_identifier
            guard application.terminate() else {
                throw LocalToolError.applicationCouldNotQuit(name)
            }
            return "Sent a graceful quit request to \(name). Check the app to confirm it closed; YouAI did not force-quit it."

        case "find_installed_applications":
            let args = try decode(FindApplicationsArguments.self, from: action.call.function.arguments)
            let query = args.query.trimmingCharacters(in: .whitespacesAndNewlines)
            let directories = [
                URL(fileURLWithPath: "/Applications", isDirectory: true),
                URL(fileURLWithPath: "/System/Applications", isDirectory: true),
                FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications", isDirectory: true)
            ]
            var seen = Set<String>()
            var matches: [ApplicationSearchResult] = []
            for directory in directories {
                guard let urls = try? FileManager.default.contentsOfDirectory(
                    at: directory,
                    includingPropertiesForKeys: nil,
                    options: [.skipsHiddenFiles]
                ) else { continue }
                for url in urls where url.pathExtension.lowercased() == "app" {
                    guard let bundle = Bundle(url: url),
                          let identifier = bundle.bundleIdentifier else { continue }
                    let name = url.deletingPathExtension().lastPathComponent
                    guard name.localizedCaseInsensitiveContains(query) || identifier.localizedCaseInsensitiveContains(query),
                          seen.insert(identifier).inserted else { continue }
                    matches.append(ApplicationSearchResult(name: name, bundleIdentifier: identifier))
                    if matches.count >= 30 { break }
                }
                if matches.count >= 30 { break }
            }
            let data = try JSONEncoder().encode(matches)
            return "Matching installed applications (maximum 30): \(String(data: data, encoding: .utf8) ?? "[]")"

        case "launch_application":
            let args = try decode(LaunchApplicationArguments.self, from: action.call.function.arguments)
            guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: args.bundle_identifier) else {
                throw LocalToolError.applicationNotFound(args.bundle_identifier)
            }
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = false
            return try await withCheckedThrowingContinuation { continuation in
                NSWorkspace.shared.openApplication(at: appURL, configuration: configuration) { app, error in
                    if let error {
                        continuation.resume(throwing: error)
                    } else if let app, !app.isTerminated {
                        continuation.resume(returning: "macOS returned the running application \(app.localizedName ?? args.bundle_identifier) (PID \(app.processIdentifier)). It was launched without intentionally bringing its window to the foreground.")
                    } else {
                        continuation.resume(throwing: LocalToolError.applicationCouldNotLaunch(args.bundle_identifier))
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
            completionResultAction = .openURL(url)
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
            return "Folder access granted for this YouAI session. YouAI can search filenames inside this folder only."

        case "search_files":
            let args = try decode(SearchFilesArguments.self, from: action.call.function.arguments)
            guard let root = authorizedFolderURL else { throw LocalToolError.folderNotSelected }
            let query = args.query.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !query.isEmpty else { throw LocalToolError.invalidArguments }
            do {
                // Force an access check before starting the enumerator; FileManager's
                // enumerator otherwise can silently return zero items on TCC denial.
                _ = try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
            } catch {
                throw LocalToolError.folderAccessDenied(root.lastPathComponent)
            }
            let normalizedQuery = Self.normalizedSearchText(query)
            guard !normalizedQuery.isEmpty else { throw LocalToolError.invalidArguments }

            let searchResult = await Task.detached(priority: .userInitiated) {
                let enumerator = FileManager.default.enumerator(
                    at: root,
                    includingPropertiesForKeys: [.isDirectoryKey],
                    options: [.skipsHiddenFiles, .skipsPackageDescendants]
                )
                var found: [FileSearchMatch] = []
                var inspected = 0
                while let candidate = enumerator?.nextObject() as? URL, inspected < 5_000, found.count < 25 {
                    inspected += 1
                    let resolvedCandidate = candidate.resolvingSymlinksInPath().standardizedFileURL
                    guard FileScopePolicy.isWithinAuthorizedRoot(candidate: resolvedCandidate, root: root),
                          (candidate.lastPathComponent.localizedCaseInsensitiveContains(query)
                            || Self.normalizedSearchText(candidate.lastPathComponent).contains(normalizedQuery)) else { continue }
                    let values = try? candidate.resourceValues(forKeys: [.isDirectoryKey])
                    found.append(FileSearchMatch(url: resolvedCandidate, isDirectory: values?.isDirectory ?? false))
                }
                return (found, inspected)
            }.value

            selectedFiles.removeAll()
            let matches = searchResult.0.map { match -> SearchResult in
                let id = UUID().uuidString
                selectedFiles[id] = match.url
                return SearchResult(id: id, name: match.url.lastPathComponent, isDirectory: match.isDirectory)
            }
            let data = try JSONEncoder().encode(matches)
            let json = String(data: data, encoding: .utf8) ?? "[]"
            return "Searched up to \(searchResult.1) items. Matching files/folders (maximum 25): \(json)"

        case "inspect_running_app":
            let args = try decode(InspectRunningAppArguments.self, from: action.call.function.arguments)
            return try accessibility.inspectApplication(bundleIdentifier: args.bundle_identifier)

        case "click_accessibility_element":
            let args = try decode(ElementIDArguments.self, from: action.call.function.arguments)
            return try accessibility.press(args.element_id)

        case "set_accessibility_text":
            let args = try decode(SetAccessibilityTextArguments.self, from: action.call.function.arguments)
            return try accessibility.setText(args.text, for: args.element_id)

        case "copy_file_to_clipboard":
            let args = try decode(CopyFileToClipboardArguments.self, from: action.call.function.arguments)
            guard let root = authorizedFolderURL,
                  let selectedURL = selectedFiles[args.file_id] else {
                throw LocalToolError.fileNotFound
            }
            let url = selectedURL.resolvingSymlinksInPath().standardizedFileURL
            guard FileScopePolicy.isWithinAuthorizedRoot(candidate: url, root: root) else {
                throw LocalToolError.fileOutsideAuthorizedFolder
            }
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), !isDirectory.boolValue else {
                throw LocalToolError.fileNotFound
            }
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            guard pasteboard.writeObjects([url as NSURL]) else { throw LocalToolError.invalidArguments }
            return "Copied a file reference for \(url.lastPathComponent) to the clipboard. The file has not been sent."

        case "press_keyboard_shortcut":
            let args = try decode(KeyboardShortcutArguments.self, from: action.call.function.arguments)
            return try await accessibility.pressKeyboardShortcut(args.shortcut)

        case "read_file_text":
            let args = try decode(ReadFileTextArguments.self, from: action.call.function.arguments)
            guard let root = authorizedFolderURL,
                  let selectedURL = selectedFiles[args.file_id] else {
                throw LocalToolError.fileNotFound
            }
            let url = selectedURL.resolvingSymlinksInPath().standardizedFileURL
            guard FileScopePolicy.isWithinAuthorizedRoot(candidate: url, root: root) else {
                throw LocalToolError.fileOutsideAuthorizedFolder
            }
            let ext = url.pathExtension.lowercased()
            if ext == "pdf" {
                let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
                let size = (attributes[.size] as? NSNumber)?.intValue ?? 0
                guard size <= 20 * 1_024 * 1_024 else { throw LocalToolError.invalidArguments }
                guard let document = PDFDocument(url: url),
                      let extracted = document.string,
                      !extracted.isEmpty else {
                    throw LocalToolError.invalidArguments
                }
                return "Extracted PDF text from \(url.lastPathComponent) (truncated to 100,000 characters):\n\(String(extracted.prefix(100_000)))"
            }

            let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
            let size = (attributes[.size] as? NSNumber)?.intValue ?? 0
            guard size <= 128 * 1_024 else { throw LocalToolError.invalidArguments }
            let data = try Data(contentsOf: url, options: [.mappedIfSafe])
            guard let text = String(data: data, encoding: .utf8) else { throw LocalToolError.invalidArguments }
            return "Read text file \(url.lastPathComponent) (truncated to 100,000 characters):\n\(String(text.prefix(100_000)))"

        case "open_file":
            let args = try decode(OpenFileArguments.self, from: action.call.function.arguments)
            guard let root = authorizedFolderURL else { throw LocalToolError.folderNotSelected }
            guard let selectedURL = selectedFiles[args.file_id] else { throw LocalToolError.fileNotFound }
            let url = selectedURL.resolvingSymlinksInPath().standardizedFileURL
            let resolvedURL = url.resolvingSymlinksInPath().standardizedFileURL
            guard FileScopePolicy.isWithinAuthorizedRoot(candidate: resolvedURL, root: root) else {
                throw LocalToolError.fileOutsideAuthorizedFolder
            }
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: resolvedURL.path, isDirectory: &isDirectory), !isDirectory.boolValue else {
                throw LocalToolError.fileNotFound
            }
            guard NSWorkspace.shared.open(resolvedURL) else { throw LocalToolError.fileNotFound }
            completionResultAction = .revealFile(resolvedURL, authorizedRoot: root)
            return "Opened \(url.lastPathComponent)."

        default:
            throw LocalToolError.unknownTool(action.call.function.name)
        }
    }

    private func makeWhatsAppAttachmentPreview(for url: URL) -> NSImage? {
        let ext = url.pathExtension.lowercased()
        if ["png", "jpg", "jpeg", "gif", "heic", "tif", "tiff", "bmp", "webp"].contains(ext) {
            return NSImage(contentsOf: url)
        }
        if ext == "pdf", let document = PDFDocument(url: url), let page = document.page(at: 0) {
            return page.thumbnail(of: NSSize(width: 280, height: 340), for: .mediaBox)
        }
        return nil
    }

    nonisolated private static func normalizedSearchText(_ value: String) -> String {
        value.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .filter { $0.isLetter || $0.isNumber }
    }

    private func decode<T: Decodable>(_ type: T.Type, from string: String) throws -> T {
        guard let data = string.data(using: .utf8) else { throw LocalToolError.invalidArguments }
        return try JSONDecoder().decode(type, from: data)
    }
}
