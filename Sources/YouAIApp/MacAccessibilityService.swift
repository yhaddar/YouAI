import AppKit
import ApplicationServices
import CoreGraphics
import Darwin
import Foundation
import YouAICore

enum AccessibilityServiceError: LocalizedError {
    case permissionRequired
    case noTargetApplication
    case staleElement
    case unsupportedElement
    case whatsappAttachmentRequiresDedicatedFlow
    case whatsappConversationNotVerified
    case whatsappComposerNotFound
    case whatsappDraftStagingUncertain
    case whatsappComposerNotEmpty
    case whatsappSendButtonNotFound
    case whatsappBackgroundActionUnavailable
    case whatsappBackgroundFocusChanged
    case whatsappApprovalExpired
    case whatsappSendUncertain
    case whatsappAttachmentPreviewNotVerified
    case whatsappAttachmentSendUncertain
    case whatsappAttachmentFileInvalid
    case whatsappClipboardUnavailable
    case actionFailed(AXError)

    var errorDescription: String? {
        switch self {
        case .permissionRequired:
            return "Enable YouAI in System Settings → Privacy & Security → Accessibility, then ask YouAI to inspect the app again."
        case .noTargetApplication:
            return "No other running application is available to inspect."
        case .staleElement:
            return "That UI control is no longer available. Inspect the app again before trying another action."
        case .unsupportedElement:
            return "That UI element does not support the requested action."
        case .whatsappAttachmentRequiresDedicatedFlow:
            return "Pasting or uploading in WhatsApp is blocked unless a dedicated workflow verifies the exact recipient, file preview and final approval."
        case .whatsappConversationNotVerified:
            return "YouAI could not verify that the currently selected WhatsApp conversation belongs to the exact recipient. Select the correct conversation and try again."
        case .whatsappComposerNotFound:
            return "YouAI could not identify one unambiguous WhatsApp message field. No message was sent."
        case .whatsappDraftStagingUncertain:
            return "YouAI could not verify the exact draft was staged. No Send action was attempted; inspect WhatsApp's draft before retrying and bring WhatsApp to the foreground if needed."
        case .whatsappComposerNotEmpty:
            return "The WhatsApp message field already contains an unsent draft. YouAI will not overwrite it. Clear or save that draft, then try again."
        case .whatsappSendButtonNotFound:
            return "YouAI could not identify one unambiguous WhatsApp Send control. No message was sent."
        case .whatsappBackgroundActionUnavailable:
            return "WhatsApp did not confirm the background Accessibility action. The send outcome is uncertain; inspect the conversation and staged draft before any retry."
        case .whatsappBackgroundFocusChanged:
            return "The frontmost app changed during the WhatsApp background operation. YouAI stopped without switching apps; inspect the conversation and staged draft before any retry."
        case .whatsappApprovalExpired:
            return "The WhatsApp approval expired or no longer matches the exact staged recipient and message. Prepare it again."
        case .whatsappSendUncertain:
            return "WhatsApp's send outcome could not be verified. Do not retry automatically; inspect the conversation before trying again."
        case .whatsappAttachmentPreviewNotVerified:
            return "WhatsApp did not expose a verifiable preview of the exact attachment. YouAI did not press Send; inspect the chat and remove any staged preview before retrying."
        case .whatsappAttachmentSendUncertain:
            return "The WhatsApp attachment send outcome could not be verified. Do not retry automatically; inspect the conversation first."
        case .whatsappAttachmentFileInvalid:
            return "The selected attachment is no longer a regular local file. Search for it again before sending."
        case .whatsappClipboardUnavailable:
            return "YouAI could not safely stage or restore the clipboard. The attachment was not sent; inspect WhatsApp and the clipboard before retrying."
        case let .actionFailed(error):
            return "macOS Accessibility action failed: \(error.rawValue)."
        }
    }
}

@MainActor
final class MacAccessibilityService {
    struct ElementDetails {
        let applicationName: String
        let role: String
        let label: String
    }

    private struct ElementSnapshot: Encodable {
        let id: String?
        let role: String
        let title: String?
        let description: String?
        let identifier: String?
        let depth: Int
    }

    private struct PreparedWhatsAppMessage {
        let processID: pid_t
        let recipient: String
        let phoneSuffix: String?
        let message: String
        var approval: WhatsAppMessageApproval
    }

    private var elements: [String: AXUIElement] = [:]
    private var inspectedProcessID: pid_t?
    private var inspectedBundleIdentifier: String?
    private var inspectedWhatsAppContext = false
    private var preparedWhatsAppMessages: [String: PreparedWhatsAppMessage] = [:]

    var isWhatsAppContext: Bool { inspectedWhatsAppContext }

    func isTrusted() -> Bool {
        AXIsProcessTrusted()
    }

    func requestPermissionPrompt() -> Bool {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    func inspectApplication(bundleIdentifier: String) throws -> String {
        guard AXIsProcessTrusted() else {
            _ = requestPermissionPrompt()
            throw AccessibilityServiceError.permissionRequired
        }
        guard bundleIdentifier.range(of: #"^[A-Za-z0-9.-]+$"#, options: .regularExpression) != nil,
              let application = NSWorkspace.shared.runningApplications.first(where: {
                  $0.bundleIdentifier == bundleIdentifier &&
                  $0.activationPolicy == .regular &&
                  !$0.isTerminated
              }) else {
            throw AccessibilityServiceError.noTargetApplication
        }

        let appElement = AXUIElementCreateApplication(application.processIdentifier)
        AXUIElementSetMessagingTimeout(appElement, 2.0)
        elements.removeAll()
        inspectedProcessID = application.processIdentifier
        inspectedBundleIdentifier = bundleIdentifier

        var windowsValue: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windowsValue)
        guard error == .success else { throw AccessibilityServiceError.actionFailed(error) }
        let windows = windowsValue as? [AXUIElement] ?? []
        let hasWhatsAppWindow = windows.contains { window in
            (stringAttribute(window, kAXTitleAttribute as CFString) ?? "")
                .localizedCaseInsensitiveContains("whatsapp")
        }
        inspectedWhatsAppContext = bundleIdentifier.localizedCaseInsensitiveContains("whatsapp") || hasWhatsAppWindow

        var snapshots: [ElementSnapshot] = []
        for window in windows.prefix(5) {
            appendSnapshot(for: window, depth: 0, into: &snapshots)
            if snapshots.count >= 80 { break }
        }

        let payload: [String: Any] = [
            "application": application.localizedName ?? "Unknown application",
            "bundle_identifier": bundleIdentifier,
            "windows_inspected": min(windows.count, 5),
            "elements": try JSONSerialization.jsonObject(with: JSONEncoder().encode(snapshots))
        ]
        let data = try JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
        return String(data: data, encoding: .utf8) ?? "{}"
    }

    func details(for elementID: String, requireTextField: Bool = false) throws -> ElementDetails {
        guard let element = elements[elementID],
              let processID = inspectedProcessID,
              belongsToProcess(element, processID: processID),
              let application = NSRunningApplication(processIdentifier: processID) else {
            throw AccessibilityServiceError.staleElement
        }
        let role = stringAttribute(element, kAXRoleAttribute as CFString) ?? "Unknown"
        if requireTextField {
            guard ["AXTextField", "AXTextArea", "AXComboBox"].contains(role) else {
                throw AccessibilityServiceError.unsupportedElement
            }
            var settable = DarwinBoolean(false)
            let status = AXUIElementIsAttributeSettable(element, kAXValueAttribute as CFString, &settable)
            guard status == .success, settable.boolValue else {
                throw AccessibilityServiceError.unsupportedElement
            }
        } else {
            let actions = actionNames(for: element)
            guard actions.contains(kAXPressAction as String) else {
                throw AccessibilityServiceError.unsupportedElement
            }
        }
        let title = stringAttribute(element, kAXTitleAttribute as CFString)
            ?? stringAttribute(element, kAXDescriptionAttribute as CFString)
            ?? stringAttribute(element, kAXIdentifierAttribute as CFString)
        guard let title, !title.isEmpty else { throw AccessibilityServiceError.unsupportedElement }
        return ElementDetails(
            applicationName: application.localizedName ?? "the selected app",
            role: role,
            label: String(title.prefix(100))
        )
    }

    func pressKeyboardShortcut(_ shortcut: String) async throws -> String {
        guard AXIsProcessTrusted() else { throw AccessibilityServiceError.permissionRequired }
        guard let processID = inspectedProcessID,
              let application = NSRunningApplication(processIdentifier: processID),
              !application.isTerminated else {
            throw AccessibilityServiceError.staleElement
        }

        let keyCode: CGKeyCode
        let flags: CGEventFlags
        switch shortcut {
        case "tab":
            keyCode = 48
            flags = []
        case "escape":
            keyCode = 53
            flags = []
        case "command+a":
            keyCode = 0
            flags = .maskCommand
        case "command+v":
            guard !inspectedWhatsAppContext else {
                throw AccessibilityServiceError.whatsappAttachmentRequiresDedicatedFlow
            }
            keyCode = 9
            flags = .maskCommand
        default:
            throw AccessibilityServiceError.unsupportedElement
        }

        guard application.activate() else {
            throw AccessibilityServiceError.staleElement
        }
        try await Task.sleep(nanoseconds: 180_000_000)
        guard let keyDown = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: false) else {
            throw AccessibilityServiceError.unsupportedElement
        }
        keyDown.flags = flags
        keyUp.flags = flags
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
        elements.removeAll()
        return "Sent the approved keyboard shortcut \(shortcut) to \(application.localizedName ?? "the selected app"). This confirms only that the keystroke was posted, not that the app completed the requested action."
    }

    func press(_ elementID: String) throws -> String {
        let details = try details(for: elementID)
        // Re-check the WhatsApp default-deny policy at execution time as well
        // as during proposal preparation. The Accessibility tree may change
        // while an approval is pending, so preparation-time checks are not enough.
        guard !WhatsAppInteractionPolicy.shouldBlockClick(
            isWhatsAppContext: inspectedWhatsAppContext,
            role: details.role,
            label: details.label
        ) else {
            throw AccessibilityServiceError.whatsappAttachmentRequiresDedicatedFlow
        }
        guard let element = elements.removeValue(forKey: elementID) else {
            throw AccessibilityServiceError.staleElement
        }
        let status = AXUIElementPerformAction(element, kAXPressAction as CFString)
        guard status == .success else { throw AccessibilityServiceError.actionFailed(status) }
        elements.removeAll()
        return "Pressed \(details.label) in \(details.applicationName)."
    }

    func setText(_ text: String, for elementID: String) throws -> String {
        let details = try details(for: elementID, requireTextField: true)
        guard let element = elements.removeValue(forKey: elementID) else {
            throw AccessibilityServiceError.staleElement
        }
        let status = AXUIElementSetAttributeValue(element, kAXValueAttribute as CFString, text as CFString)
        guard status == .success else { throw AccessibilityServiceError.actionFailed(status) }
        elements.removeAll()
        return "Entered text in the \(details.label) field in \(details.applicationName)."
    }


    /// Stages a WhatsApp message in the already-selected conversation. This never
    /// presses Send. The returned approval is bound to the exact recipient and body.
    func stageWhatsAppMessage(recipient: String, phoneSuffix: String? = nil, message: String, approvalID: String) throws -> String {
        let cleanRecipient = recipient.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanRecipient.isEmpty, cleanRecipient == recipient, cleanRecipient.count <= 160,
              phoneSuffix == nil || phoneSuffix?.range(of: #"^[0-9]{4}$"#, options: .regularExpression) != nil,
              !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              message.count <= 4_000, !approvalID.isEmpty, approvalID.count <= 160 else {
            throw AccessibilityServiceError.unsupportedElement
        }
        guard AXIsProcessTrusted() else {
            _ = requestPermissionPrompt()
            throw AccessibilityServiceError.permissionRequired
        }
        let frontmostProcessIDBefore = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let (application, windows) = try whatsAppWindows()
        guard selectedConversationMatches(windows, recipient: cleanRecipient, phoneSuffix: phoneSuffix) else {
            throw AccessibilityServiceError.whatsappConversationNotVerified
        }
        _ = try whatsAppSendButton(in: windows)
        let composer = try whatsAppComposer(in: windows)
        let existingDraft = stringAttribute(composer, kAXValueAttribute as CFString) ?? ""
        guard existingDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw AccessibilityServiceError.whatsappComposerNotEmpty
        }
        let setStatus = AXUIElementSetAttributeValue(composer, kAXValueAttribute as CFString, message as CFString)
        guard setStatus == .success,
              stringAttribute(composer, kAXValueAttribute as CFString) == message else {
            throw AccessibilityServiceError.whatsappDraftStagingUncertain
        }
        guard WhatsAppConversationPolicy.preservesFrontmostApplication(
            before: frontmostProcessIDBefore,
            after: NSWorkspace.shared.frontmostApplication?.processIdentifier
        ) else {
            throw AccessibilityServiceError.whatsappBackgroundFocusChanged
        }
        let approval = WhatsAppMessageApproval(
            approvalID: approvalID,
            recipient: cleanRecipient,
            recipientPhoneSuffix: phoneSuffix,
            message: message
        )
        preparedWhatsAppMessages[approvalID] = PreparedWhatsAppMessage(
            processID: application.processIdentifier,
            recipient: cleanRecipient,
            phoneSuffix: phoneSuffix,
            message: message,
            approval: approval
        )
        return "Staged the exact message in the verified WhatsApp conversation for \(cleanRecipient). Nothing has been sent. Review the full recipient and message in YouAI's approval card."
    }

    /// Executes one dedicated Send action after the user approves the exact staged
    /// recipient and body. The approval is consumed before the external side effect;
    /// uncertain outcomes are never retried.
    func sendPreparedWhatsAppMessage(approvalID: String) async throws -> String {
        guard var prepared = preparedWhatsAppMessages.removeValue(forKey: approvalID) else {
            throw AccessibilityServiceError.whatsappApprovalExpired
        }
        guard prepared.approval.consume(
            approvalID: approvalID,
            recipient: prepared.recipient,
            recipientPhoneSuffix: prepared.phoneSuffix,
            message: prepared.message
        ) else {
            throw AccessibilityServiceError.whatsappApprovalExpired
        }
        guard inspectedProcessID == prepared.processID,
              let application = NSRunningApplication(processIdentifier: prepared.processID),
              !application.isTerminated else {
            throw AccessibilityServiceError.staleElement
        }
        let frontmostProcessIDBefore = NSWorkspace.shared.frontmostApplication?.processIdentifier
        // Best-effort background path: use Accessibility APIs against the
        // already-inspected WhatsApp process without activating its window or
        // sending global keystrokes. Some WhatsApp/macOS versions may reject
        // background AX mutations; in that case fail closed and ask the user
        // to bring WhatsApp forward rather than silently switching apps.
        try await Task.sleep(nanoseconds: 250_000_000)
        let (_, windows) = try whatsAppWindows()
        guard selectedConversationMatches(windows, recipient: prepared.recipient, phoneSuffix: prepared.phoneSuffix) else {
            throw AccessibilityServiceError.whatsappConversationNotVerified
        }
        let composer = try whatsAppComposer(in: windows)
        guard stringAttribute(composer, kAXValueAttribute as CFString) == prepared.message else {
            throw AccessibilityServiceError.whatsappApprovalExpired
        }
        let baselineMessageCount = max(0, allVisibleStrings(in: windows).filter {
            Self.normalizedVisibleText($0) == Self.normalizedVisibleText(prepared.message)
        }.count - 1) // Exclude the exact staged composer value when exposed by AX.
        let sendButton = try whatsAppSendButton(in: windows)
        guard WhatsAppConversationPolicy.preservesFrontmostApplication(
            before: frontmostProcessIDBefore,
            after: NSWorkspace.shared.frontmostApplication?.processIdentifier
        ) else {
            throw AccessibilityServiceError.whatsappBackgroundFocusChanged
        }
        let status = AXUIElementPerformAction(sendButton, kAXPressAction as CFString)
        guard status == .success else { throw AccessibilityServiceError.whatsappBackgroundActionUnavailable }

        try await Task.sleep(nanoseconds: 1_000_000_000)
        let (_, afterWindows) = try whatsAppWindows()
        guard WhatsAppConversationPolicy.preservesFrontmostApplication(
            before: frontmostProcessIDBefore,
            after: NSWorkspace.shared.frontmostApplication?.processIdentifier
        ) else {
            throw AccessibilityServiceError.whatsappBackgroundFocusChanged
        }
        guard selectedConversationMatches(afterWindows, recipient: prepared.recipient, phoneSuffix: prepared.phoneSuffix) else {
            throw AccessibilityServiceError.whatsappSendUncertain
        }
        let afterMessageCount = allVisibleStrings(in: afterWindows).filter {
            Self.normalizedVisibleText($0) == Self.normalizedVisibleText(prepared.message)
        }.count
        let messageVisible = WhatsAppConversationPolicy.hasNewVisibleOccurrence(
            beforeCount: baselineMessageCount,
            afterCount: afterMessageCount
        )
        let composerCleared: Bool
        if let composer = try? whatsAppComposer(in: afterWindows) {
            composerCleared = (stringAttribute(composer, kAXValueAttribute as CFString) ?? "").isEmpty
        } else {
            composerCleared = false
        }
        guard messageVisible, composerCleared else { throw AccessibilityServiceError.whatsappSendUncertain }
        return "WhatsApp reports the exact message as visible in the verified conversation with \(prepared.recipient). The send was attempted once and visually verified; YouAI will not retry it."
    }

    func discardPreparedWhatsAppMessage(approvalID: String) {
        guard let prepared = preparedWhatsAppMessages.removeValue(forKey: approvalID),
              let (_, windows) = try? whatsAppWindows(),
              let composer = try? whatsAppComposer(in: windows),
              stringAttribute(composer, kAXValueAttribute as CFString) == prepared.message else { return }
        _ = AXUIElementSetAttributeValue(composer, kAXValueAttribute as CFString, "" as CFString)
    }


    /// Confirms the selected WhatsApp conversation before presenting an attachment
    /// approval. This method does not modify WhatsApp or the clipboard.
    func verifySelectedWhatsAppConversation(recipient: String, phoneSuffix: String? = nil) throws -> String {
        let cleanRecipient = recipient.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleanRecipient == recipient, !cleanRecipient.isEmpty else {
            throw AccessibilityServiceError.whatsappConversationNotVerified
        }
        let (_, windows) = try whatsAppWindows()
        guard selectedConversationMatches(windows, recipient: cleanRecipient, phoneSuffix: phoneSuffix) else {
            throw AccessibilityServiceError.whatsappConversationNotVerified
        }
        return "Verified the currently selected WhatsApp conversation for \(cleanRecipient)."
    }

    /// Stages a file reference only after the exact attachment approval has been
    /// consumed by LocalToolExecutor. It verifies the preview before pressing Send.
    func sendWhatsAppAttachment(recipient: String, phoneSuffix: String? = nil, fileURL: URL, caption: String) async throws -> String {
        guard fileURL.isFileURL else { throw AccessibilityServiceError.whatsappAttachmentFileInvalid }
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: fileURL.path, isDirectory: &isDirectory),
              !isDirectory.boolValue else {
            throw AccessibilityServiceError.whatsappAttachmentFileInvalid
        }
        let (application, initialWindows) = try whatsAppWindows()
        guard selectedConversationMatches(initialWindows, recipient: recipient, phoneSuffix: phoneSuffix) else {
            throw AccessibilityServiceError.whatsappConversationNotVerified
        }
        guard application.activate() else { throw AccessibilityServiceError.staleElement }
        try await Task.sleep(nanoseconds: 250_000_000)
        let (_, windows) = try whatsAppWindows()
        guard selectedConversationMatches(windows, recipient: recipient, phoneSuffix: phoneSuffix) else {
            throw AccessibilityServiceError.whatsappConversationNotVerified
        }
        let baselineFileCount = allVisibleStrings(in: windows).filter {
            $0.localizedCaseInsensitiveContains(fileURL.lastPathComponent)
        }.count
        let baselineCaptionCount = caption.isEmpty ? 0 : allVisibleStrings(in: windows).filter {
            Self.normalizedVisibleText($0) == Self.normalizedVisibleText(caption)
        }.count
        let initialComposer = try whatsAppComposer(in: windows)
        let existingDraft = stringAttribute(initialComposer, kAXValueAttribute as CFString) ?? ""
        guard existingDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw AccessibilityServiceError.whatsappComposerNotEmpty
        }

        try await pasteFileReferencePreservingClipboard(fileURL, into: application)
        try await Task.sleep(nanoseconds: 750_000_000)
        let (_, previewWindows) = try whatsAppWindows()
        guard selectedConversationMatches(previewWindows, recipient: recipient, phoneSuffix: phoneSuffix) else {
            throw AccessibilityServiceError.whatsappConversationNotVerified
        }
        let previewStrings = allVisibleStrings(in: previewWindows)
        guard previewStrings.contains(where: {
            $0.localizedCaseInsensitiveContains(fileURL.lastPathComponent)
        }) else {
            throw AccessibilityServiceError.whatsappAttachmentPreviewNotVerified
        }
        let captionComposer = try whatsAppComposer(in: previewWindows)
        if !caption.isEmpty {
            let setStatus = AXUIElementSetAttributeValue(captionComposer, kAXValueAttribute as CFString, caption as CFString)
            guard setStatus == .success,
                  stringAttribute(captionComposer, kAXValueAttribute as CFString) == caption else {
                throw AccessibilityServiceError.whatsappAttachmentPreviewNotVerified
            }
        } else {
            let previewCaption = stringAttribute(captionComposer, kAXValueAttribute as CFString) ?? ""
            guard previewCaption.isEmpty else {
                throw AccessibilityServiceError.whatsappAttachmentPreviewNotVerified
            }
        }
        let sendButton = try whatsAppSendButton(in: previewWindows)
        let sendStatus = AXUIElementPerformAction(sendButton, kAXPressAction as CFString)
        guard sendStatus == .success else { throw AccessibilityServiceError.actionFailed(sendStatus) }

        try await Task.sleep(nanoseconds: 1_200_000_000)
        let (_, afterWindows) = try whatsAppWindows()
        guard selectedConversationMatches(afterWindows, recipient: recipient, phoneSuffix: phoneSuffix) else {
            throw AccessibilityServiceError.whatsappAttachmentSendUncertain
        }
        let afterStrings = allVisibleStrings(in: afterWindows)
        let afterFileCount = afterStrings.filter { $0.localizedCaseInsensitiveContains(fileURL.lastPathComponent) }.count
        let afterCaptionCount = caption.isEmpty ? baselineCaptionCount : afterStrings.filter {
            Self.normalizedVisibleText($0) == Self.normalizedVisibleText(caption)
        }.count
        let fileVisible = WhatsAppConversationPolicy.hasNewVisibleOccurrence(
            beforeCount: baselineFileCount,
            afterCount: afterFileCount
        )
        let captionVisible = caption.isEmpty || WhatsAppConversationPolicy.hasNewVisibleOccurrence(
            beforeCount: baselineCaptionCount,
            afterCount: afterCaptionCount
        )
        let composerCleared: Bool
        if let composer = try? whatsAppComposer(in: afterWindows) {
            composerCleared = (stringAttribute(composer, kAXValueAttribute as CFString) ?? "").isEmpty
        } else {
            composerCleared = false
        }
        guard fileVisible, captionVisible, composerCleared else {
            throw AccessibilityServiceError.whatsappAttachmentSendUncertain
        }
        return "WhatsApp shows the attachment \(fileURL.lastPathComponent) in the verified conversation with \(recipient). The send was attempted once and visually checked; YouAI will not retry it."
    }

    private struct PasteboardValue {
        let type: String
        let data: Data
    }

    private func pasteFileReferencePreservingClipboard(_ fileURL: URL, into application: NSRunningApplication) async throws {
        guard application.activate(),
              NSWorkspace.shared.frontmostApplication?.processIdentifier == application.processIdentifier else {
            throw AccessibilityServiceError.whatsappClipboardUnavailable
        }
        let pasteboard = NSPasteboard.general
        let initialChangeCount = pasteboard.changeCount
        let existingItems = pasteboard.pasteboardItems ?? []
        if existingItems.isEmpty && !(pasteboard.types ?? []).isEmpty {
            throw AccessibilityServiceError.whatsappClipboardUnavailable
        }
        var previousItems: [[PasteboardValue]] = []
        for item in existingItems {
            guard !item.types.isEmpty else {
                throw AccessibilityServiceError.whatsappClipboardUnavailable
            }
            var values: [PasteboardValue] = []
            for type in item.types {
                guard let data = item.data(forType: type) else {
                    throw AccessibilityServiceError.whatsappClipboardUnavailable
                }
                values.append(PasteboardValue(type: type.rawValue, data: data))
            }
            previousItems.append(values)
        }
        guard pasteboard.changeCount == initialChangeCount else {
            throw AccessibilityServiceError.whatsappClipboardUnavailable
        }
        pasteboard.clearContents()
        guard pasteboard.writeObjects([fileURL as NSURL]) else {
            _ = restorePasteboard(previousItems, onlyIfChangeCount: pasteboard.changeCount)
            throw AccessibilityServiceError.whatsappClipboardUnavailable
        }
        let temporaryChangeCount = pasteboard.changeCount
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == application.processIdentifier else {
            guard restorePasteboard(previousItems, onlyIfChangeCount: temporaryChangeCount) else {
                throw AccessibilityServiceError.whatsappClipboardUnavailable
            }
            throw AccessibilityServiceError.staleElement
        }
        guard let keyDown = CGEvent(keyboardEventSource: nil, virtualKey: 9, keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: nil, virtualKey: 9, keyDown: false) else {
            _ = restorePasteboard(previousItems, onlyIfChangeCount: temporaryChangeCount)
            throw AccessibilityServiceError.whatsappClipboardUnavailable
        }
        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
        do {
            try await Task.sleep(nanoseconds: 500_000_000)
        } catch {
            guard restorePasteboard(previousItems, onlyIfChangeCount: temporaryChangeCount) else {
                throw AccessibilityServiceError.whatsappClipboardUnavailable
            }
            throw error
        }
        guard restorePasteboard(previousItems, onlyIfChangeCount: temporaryChangeCount) else {
            throw AccessibilityServiceError.whatsappClipboardUnavailable
        }
    }

    private func restorePasteboard(_ snapshot: [[PasteboardValue]], onlyIfChangeCount expected: Int) -> Bool {
        let pasteboard = NSPasteboard.general
        guard pasteboard.changeCount == expected else { return true }
        pasteboard.clearContents()
        let items = snapshot.map { values -> NSPasteboardItem in
            let item = NSPasteboardItem()
            for value in values {
                item.setData(value.data, forType: NSPasteboard.PasteboardType(value.type))
            }
            return item
        }
        return items.isEmpty || pasteboard.writeObjects(items)
    }

    private func whatsAppWindows() throws -> (NSRunningApplication, [AXUIElement]) {
        guard let processID = inspectedProcessID,
              let application = NSRunningApplication(processIdentifier: processID),
              !application.isTerminated else {
            throw AccessibilityServiceError.noTargetApplication
        }
        let appElement = AXUIElementCreateApplication(processID)
        AXUIElementSetMessagingTimeout(appElement, 2.0)
        var windowsValue: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windowsValue)
        guard error == .success else { throw AccessibilityServiceError.actionFailed(error) }
        let windows = windowsValue as? [AXUIElement] ?? []
        let isWhatsApp = (inspectedBundleIdentifier ?? "").localizedCaseInsensitiveContains("whatsapp")
            || application.localizedName?.localizedCaseInsensitiveContains("whatsapp") == true
            || windows.contains { (stringAttribute($0, kAXTitleAttribute as CFString) ?? "").localizedCaseInsensitiveContains("whatsapp") }
        guard isWhatsApp, !windows.isEmpty else { throw AccessibilityServiceError.whatsappConversationNotVerified }
        return (application, windows)
    }

    private func selectedConversationMatches(_ windows: [AXUIElement], recipient: String, phoneSuffix: String? = nil) -> Bool {
        var conversationRows: [AXUIElement] = []
        for window in windows {
            collectConversationRows(in: window, depth: 0, insideRow: false, into: &conversationRows)
        }
        let nameMatchingRows = conversationRows.filter { element in
            allVisibleStrings(in: [element]).contains {
                Self.normalizedVisibleText($0) == Self.normalizedVisibleText(recipient)
            }
        }
        // If a Contacts-derived suffix is supplied, the same visible row must
        // expose it. This disambiguates duplicate display names without sending
        // or persisting full phone numbers.
        let matchingRows: [AXUIElement]
        if let phoneSuffix {
            guard phoneSuffix.range(of: #"^[0-9]{4}$"#, options: .regularExpression) != nil else { return false }
            matchingRows = nameMatchingRows.filter { element in
                allVisibleStrings(in: [element]).contains { WhatsAppConversationPolicy.matchesPhoneSuffix(in: $0, suffix: phoneSuffix) }
            }
        } else {
            matchingRows = nameMatchingRows
        }
        // Require one unique visible row with this exact label, and require that
        // exact row to be selected. Duplicate display names fail closed.
        let selectedCount = matchingRows.filter {
            boolAttribute($0, kAXSelectedAttribute as CFString) == true
        }.count
        return WhatsAppConversationPolicy.allowsSend(
            matchingVisibleRows: matchingRows.count,
            selectedMatchingRows: selectedCount
        )
    }

    private func collectConversationRows(
        in element: AXUIElement,
        depth: Int,
        insideRow: Bool,
        into result: inout [AXUIElement]
    ) {
        guard depth < 10, result.count < 200 else { return }
        let role = stringAttribute(element, kAXRoleAttribute as CFString) ?? ""
        let isConversationRow = !insideRow && ["AXRow", "AXOutlineRow", "AXCell"].contains(role)
        if isConversationRow { result.append(element) }
        for child in arrayAttribute(element, kAXChildrenAttribute as CFString) ?? [] {
            collectConversationRows(
                in: child,
                depth: depth + 1,
                insideRow: insideRow || isConversationRow,
                into: &result
            )
        }
    }

    private func whatsAppComposer(in windows: [AXUIElement]) throws -> AXUIElement {
        var candidates: [AXUIElement] = []
        for window in windows {
            collectWhatsAppComposers(in: window, depth: 0, into: &candidates)
        }
        guard candidates.count == 1, let composer = candidates.first else {
            throw AccessibilityServiceError.whatsappComposerNotFound
        }
        return composer
    }

    private func collectWhatsAppComposers(in element: AXUIElement, depth: Int, into result: inout [AXUIElement]) {
        guard depth < 10, result.count < 20 else { return }
        let role = stringAttribute(element, kAXRoleAttribute as CFString) ?? ""
        if ["AXTextField", "AXTextArea", "AXComboBox"].contains(role) {
            let labels = [
                stringAttribute(element, kAXPlaceholderValueAttribute as CFString),
                stringAttribute(element, kAXTitleAttribute as CFString),
                stringAttribute(element, kAXDescriptionAttribute as CFString),
                stringAttribute(element, kAXIdentifierAttribute as CFString)
            ].compactMap { $0 }.joined(separator: " ")
            let normalized = Self.normalizedVisibleText(labels)
            if normalized.contains("message") || normalized.contains("typeamessage")
                || normalized.contains("tapezunmessage") || normalized.contains("caption")
                || normalized.contains("addacaption") || normalized.contains("اكتب") {
                result.append(element)
            }
        }
        for child in arrayAttribute(element, kAXChildrenAttribute as CFString) ?? [] {
            collectWhatsAppComposers(in: child, depth: depth + 1, into: &result)
        }
    }

    private func whatsAppSendButton(in windows: [AXUIElement]) throws -> AXUIElement {
        var candidates: [AXUIElement] = []
        for window in windows {
            collectWhatsAppSendButtons(in: window, depth: 0, into: &candidates)
        }
        guard candidates.count == 1, let button = candidates.first else {
            throw AccessibilityServiceError.whatsappSendButtonNotFound
        }
        return button
    }

    private func collectWhatsAppSendButtons(in element: AXUIElement, depth: Int, into result: inout [AXUIElement]) {
        guard depth < 10, result.count < 20 else { return }
        let role = stringAttribute(element, kAXRoleAttribute as CFString) ?? ""
        if role == "AXButton" {
            let label = stringAttribute(element, kAXTitleAttribute as CFString)
                ?? stringAttribute(element, kAXDescriptionAttribute as CFString)
                ?? stringAttribute(element, kAXIdentifierAttribute as CFString)
                ?? ""
            if SendControlPolicy.isSendControlLabel(label),
               actionNames(for: element).contains(kAXPressAction as String) {
                result.append(element)
            }
        }
        for child in arrayAttribute(element, kAXChildrenAttribute as CFString) ?? [] {
            collectWhatsAppSendButtons(in: child, depth: depth + 1, into: &result)
        }
    }

    private func allVisibleStrings(in roots: [AXUIElement]) -> [String] {
        var result: [String] = []
        for root in roots { collectVisibleStrings(in: root, depth: 0, into: &result) }
        return result
    }

    private func collectVisibleStrings(in element: AXUIElement, depth: Int, into result: inout [String]) {
        guard depth < 10, result.count < 1_000 else { return }
        for attribute in [
            kAXTitleAttribute as CFString,
            kAXDescriptionAttribute as CFString,
            kAXValueAttribute as CFString
        ] {
            if let value = stringAttribute(element, attribute), !value.isEmpty {
                result.append(value)
            }
        }
        for child in arrayAttribute(element, kAXChildrenAttribute as CFString) ?? [] {
            collectVisibleStrings(in: child, depth: depth + 1, into: &result)
        }
    }

    private func boolAttribute(_ element: AXUIElement, _ attribute: CFString) -> Bool? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute, &value) == .success else { return nil }
        return (value as? NSNumber)?.boolValue
    }

    private static func normalizedVisibleText(_ value: String) -> String {
        value.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func appendSnapshot(for element: AXUIElement, depth: Int, into snapshots: inout [ElementSnapshot]) {
        guard snapshots.count < 80 else { return }
        let role = stringAttribute(element, kAXRoleAttribute as CFString) ?? "Unknown"
        let title = stringAttribute(element, kAXTitleAttribute as CFString)
        let description = stringAttribute(element, kAXDescriptionAttribute as CFString)
        let identifier = stringAttribute(element, kAXIdentifierAttribute as CFString)
        let actionableRoles = ["AXButton", "AXTextField", "AXTextArea", "AXComboBox", "AXCheckBox", "AXRadioButton", "AXPopUpButton", "AXRow", "AXCell", "AXOutlineRow", "AXLink", "AXMenuItem", "AXDisclosureTriangle", "AXTabGroup", "AXSwitch"]
        var elementID: String?
        if actionableRoles.contains(role) {
            elementID = UUID().uuidString
            if let elementID { elements[elementID] = element }
        }
        snapshots.append(ElementSnapshot(
            id: elementID,
            role: role,
            title: title.map { String($0.prefix(100)) },
            description: description.map { String($0.prefix(100)) },
            identifier: identifier.map { String($0.prefix(100)) },
            depth: depth
        ))

        guard depth < 4, snapshots.count < 80,
              let children = arrayAttribute(element, kAXChildrenAttribute as CFString) else { return }
        for child in children {
            appendSnapshot(for: child, depth: depth + 1, into: &snapshots)
            if snapshots.count >= 80 { break }
        }
    }

    private func belongsToProcess(_ element: AXUIElement, processID: pid_t) -> Bool {
        var actualProcessID: pid_t = 0
        return AXUIElementGetPid(element, &actualProcessID) == .success && actualProcessID == processID
    }

    private func stringAttribute(_ element: AXUIElement, _ attribute: CFString) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute, &value) == .success else { return nil }
        return value as? String
    }

    private func arrayAttribute(_ element: AXUIElement, _ attribute: CFString) -> [AXUIElement]? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute, &value) == .success else { return nil }
        return value as? [AXUIElement]
    }

    private func actionNames(for element: AXUIElement) -> [String] {
        var namesValue: CFArray?
        guard AXUIElementCopyActionNames(element, &namesValue) == .success,
              let namesValue else { return [] }
        return namesValue as? [String] ?? []
    }
}
