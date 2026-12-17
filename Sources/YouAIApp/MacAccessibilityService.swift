import AppKit
import ApplicationServices
import CoreGraphics
import Darwin
import Foundation

enum AccessibilityServiceError: LocalizedError {
    case permissionRequired
    case noTargetApplication
    case staleElement
    case unsupportedElement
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

    private var elements: [String: AXUIElement] = [:]
    private var inspectedProcessID: pid_t?

    func isTrusted() -> Bool {
        AXIsProcessTrusted()
    }

    func requestPermissionPrompt() -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    func inspectSelectedApplication() throws -> String {
        guard AXIsProcessTrusted() else {
            _ = requestPermissionPrompt()
            throw AccessibilityServiceError.permissionRequired
        }
        let applications = NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }
            .sorted { ($0.localizedName ?? "").localizedCaseInsensitiveCompare($1.localizedName ?? "") == .orderedAscending }
        guard !applications.isEmpty else { throw AccessibilityServiceError.noTargetApplication }

        let alert = NSAlert()
        alert.messageText = "Choose an application to inspect"
        alert.informativeText = "YouAI reads visible control labels and roles only. Text-field contents are not read."
        let picker = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 320, height: 26), pullsDown: false)
        for application in applications.prefix(30) {
            picker.addItem(withTitle: application.localizedName ?? application.bundleIdentifier ?? "Unknown app")
            picker.lastItem?.representedObject = application
        }
        alert.accessoryView = picker
        alert.addButton(withTitle: "Inspect selected app")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn,
              let application = picker.selectedItem?.representedObject as? NSRunningApplication else {
            throw AccessibilityServiceError.noTargetApplication
        }

        let appElement = AXUIElementCreateApplication(application.processIdentifier)
        AXUIElementSetMessagingTimeout(appElement, 2.0)
        elements.removeAll()
        inspectedProcessID = application.processIdentifier

        var windowsValue: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windowsValue)
        guard error == .success else { throw AccessibilityServiceError.actionFailed(error) }
        let windows = windowsValue as? [AXUIElement] ?? []

        var snapshots: [ElementSnapshot] = []
        for window in windows.prefix(5) {
            appendSnapshot(for: window, depth: 0, into: &snapshots)
            if snapshots.count >= 80 { break }
        }

        let payload: [String: Any] = [
            "application": application.localizedName ?? "Unknown application",
            "bundle_identifier": application.bundleIdentifier ?? "",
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
        case "return":
            keyCode = 36
            flags = []
        case "tab":
            keyCode = 48
            flags = []
        case "escape":
            keyCode = 53
            flags = []
        case "space":
            keyCode = 49
            flags = []
        case "command+a":
            keyCode = 0
            flags = .maskCommand
        case "command+v":
            keyCode = 9
            flags = .maskCommand
        default:
            throw AccessibilityServiceError.unsupportedElement
        }

        guard application.activate(options: [.activateIgnoringOtherApps]) else {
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

    private func appendSnapshot(for element: AXUIElement, depth: Int, into snapshots: inout [ElementSnapshot]) {
        guard snapshots.count < 80 else { return }
        let role = stringAttribute(element, kAXRoleAttribute as CFString) ?? "Unknown"
        let title = stringAttribute(element, kAXTitleAttribute as CFString)
        let description = stringAttribute(element, kAXDescriptionAttribute as CFString)
        let identifier = stringAttribute(element, kAXIdentifierAttribute as CFString)
        let actionableRoles = ["AXButton", "AXTextField", "AXTextArea", "AXComboBox", "AXCheckBox", "AXRadioButton", "AXPopUpButton", "AXRow", "AXCell", "AXLink", "AXMenuItem", "AXDisclosureTriangle", "AXTabGroup", "AXSwitch"]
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
