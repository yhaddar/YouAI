import SwiftUI
import Contacts
import ServiceManagement
import ApplicationServices
import AppKit
import AVFoundation
import Speech
import Security
import UserNotifications

struct SettingsView: View {
    var onClose: () -> Void = {}
    var onHide: () -> Void = {}
    @AppStorage("provider.endpoint") private var endpoint = "http://127.0.0.1:31415/v1/chat/completions"
    @AppStorage("provider.model") private var model = "auto"
    @AppStorage("voice.speakResponses") private var speakResponses = false
    @AppStorage("voice.speakTaskCompletions") private var speakTaskCompletions = true
    @AppStorage("notifications.taskCompletions") private var taskNotifications = true
    @AppStorage("voice.language") private var voiceLanguage = "auto"
    @AppStorage("privacy.saveConversationHistory") private var saveConversationHistory = false
    @State private var apiKey = SecureCredentialStore.read()
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var isTestingConnection = false
    @State private var accessibilityTrusted = AXIsProcessTrusted()
    @State private var microphoneStatus = AVCaptureDevice.authorizationStatus(for: .audio)
    @State private var speechStatus = SFSpeechRecognizer.authorizationStatus()
    @State private var contactsStatus = CNContactStore.authorizationStatus(for: .contacts)
    @State private var notificationStatus: UNAuthorizationStatus = .notDetermined
    @State private var statusMessage: String?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Assistant Settings").font(.title2.weight(.semibold))
                    Text("Configure your assistant").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Hide", action: onHide)
                    .keyboardShortcut("h", modifiers: .command)
                Button("Close", action: onClose)
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
            Divider()
            Form {
            Section("API Key & Provider") {
                TextField("API endpoint", text: $endpoint)
                    .textFieldStyle(.roundedBorder)
                TextField("Model", text: $model).textFieldStyle(.roundedBorder)
                SecureField("API key (required to chat)", text: $apiKey)
                    .textFieldStyle(.roundedBorder)
                HStack {
                    Button("Save API Key") {
                        do {
                            try SecureCredentialStore.save(apiKey.trimmingCharacters(in: .whitespacesAndNewlines))
                            apiKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
                            statusMessage = apiKey.isEmpty ? "Saved: API key cleared." : "API key saved securely in Keychain."
                        } catch {
                            statusMessage = error.localizedDescription
                        }
                    }
                    Button {
                        Task { await testConnection() }
                    } label: {
                        if isTestingConnection {
                            ProgressView().controlSize(.small)
                        } else {
                            Text("Test connection")
                        }
                    }
                    .disabled(isTestingConnection)
                }
                Text("Test connection checks both a normal chat response and whether the provider returns an OpenAI-compatible tool call. Local app/file actions depend on tool-calling support. Save your API key first; the key is never displayed.") 
                    .font(.caption).foregroundStyle(.secondary)
                Text("Default endpoint: http://127.0.0.1:31415/v1/chat/completions · Model: auto")
                    .font(.caption).foregroundStyle(.secondary)
                Text("For security, HTTP is allowed only for the local 127.0.0.1 service. Remote provider endpoints must use HTTPS.")
                    .font(.caption).foregroundStyle(.secondary)
                Text("You can open and use the assistant without an API key. A key is required only when you send a message. Add any API key compatible with your configured OpenAI-compatible endpoint. The key is stored securely in macOS Keychain, never in UserDefaults or source code.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Voice") {
                Toggle("Speak assistant responses", isOn: $speakResponses)
                Picker("Speech language (input & output)", selection: $voiceLanguage) {
                    Text("Automatic (match the conversation)").tag("auto")
                    Text("Moroccan Arabic / Darija").tag("ar")
                    Text("French").tag("fr")
                    Text("English").tag("en")
                }
                Text("Automatic mode detects the language of each response for speech output and uses your Mac’s current locale for on-device speech recognition. Choose a fixed language if you prefer.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Task notifications") {
                Toggle("Show a macOS notification when a task finishes", isOn: $taskNotifications)
                Toggle("Announce task results aloud", isOn: $speakTaskCompletions)
                permissionRow("macOS notification permission", status: notificationStatusText)
                Button(notificationStatus == .denied ? "Open Notification Settings" : "Request notification permission") {
                    if notificationStatus == .denied {
                        openNotificationSettings()
                    } else {
                        Task {
                            _ = await TaskCompletionAnnouncer.shared.requestNotificationAuthorization()
                            notificationStatus = await TaskCompletionAnnouncer.shared.authorizationStatus()
                        }
                    }
                }
                .disabled(notificationStatus == .authorized || notificationStatus == .provisional)
                if notificationStatus == .denied {
                    Text("macOS won't show the permission prompt again after denial. Open System Settings → Notifications → the assistant and enable notifications.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Text("The assistant announces completed or failed tasks while your macOS user session is unlocked, including when you are working in another app. Grant notification permission here before relying on alerts; task completion will not trigger a permission popup. Announcements are suppressed while the screen is locked or the macOS user session is inactive. These settings are separate from spoken chat replies.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Permissions") {
                permissionRow("Accessibility", status: accessibilityTrusted ? "Enabled" : "Not enabled")
                Button("Request Accessibility Permission") {
                    requestAccessibilityPermission()
                }
                Button("Open Accessibility Settings") {
                    openPrivacySettings("Privacy_Accessibility")
                }
                Text("After enabling the assistant, return here. The status refreshes when it becomes active. macOS does not let apps grant this permission to themselves.")
                    .font(.caption).foregroundStyle(.secondary)

                permissionRow("Microphone", status: microphoneStatusText)
                Button("Open Microphone Settings") {
                    openPrivacySettings("Privacy_Microphone")
                }

                permissionRow("Speech Recognition", status: speechStatusText)
                Button("Open Speech Recognition Settings") {
                    openPrivacySettings("Privacy_SpeechRecognition")
                }

                permissionRow("Contacts", status: contactsStatusText)
                Button("Open Contacts Settings") {
                    openPrivacySettings("Privacy_Contacts")
                }
                Text("Contacts are accessed only when you ask the assistant to find someone or place a call. Matching names and masked phone suffixes are sent to the configured AI provider; full phone numbers stay on this Mac and appear only in the local call-approval screen.")
                    .font(.caption).foregroundStyle(.secondary)

                permissionRow("App control (Accessibility API)", status: accessibilityTrusted ? "Available" : "Needs approval")
                Text("WhatsApp UI inspection uses Accessibility. It does not require the separate Automation permission unless a future feature controls apps through Apple Events.")
                    .font(.caption).foregroundStyle(.secondary)

                Text("Microphone and Speech Recognition are requested only when you press Push to Talk. Downloads is the default filename-search location and is accessed only when you ask to search it. macOS may ask you to allow Downloads access. You can explicitly choose another folder when needed. Full Disk Access is not required and is intentionally not requested.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Conversation history") {
                Toggle("Save encrypted chat history on this Mac", isOn: $saveConversationHistory)
                Text("When enabled, chat messages and provider tool context are encrypted with AES-GCM. The encryption key is stored in macOS Keychain and the local history file uses restricted permissions. If you approve reading a document, its extracted text may be included in this encrypted history.")
                    .font(.caption).foregroundStyle(.secondary)
                Text("Turning this off stops future saves but does not erase existing history. Use the trash button in the chat header to clear the current conversation and its saved history.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            TaskHistorySection()
            Section("Activity & Privacy") {
                Button("Open local action audit log in Finder") {
                    ActionAuditLogger.shared.revealInFinder()
                }
                Text("The local audit log records timestamps, tool names and outcomes only. It does not store message text, file contents, recipient names, clipboard data or absolute file paths.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("macOS") {
                Toggle("Launch assistant at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in
                        do {
                            if enabled { try SMAppService.mainApp.register() }
                            else { try SMAppService.mainApp.unregister() }
                            statusMessage = "Login item preference updated."
                        } catch {
                            launchAtLogin = SMAppService.mainApp.status == .enabled
                            statusMessage = error.localizedDescription
                        }
                    }
                Text("macOS may ask you to confirm the login item in System Settings.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let statusMessage {
                Text(statusMessage).font(.caption).foregroundStyle(.secondary)
            }
        }
            .formStyle(.grouped)
        }
        .onAppear {
            refreshPermissionStatus()
            Task { notificationStatus = await TaskCompletionAnnouncer.shared.authorizationStatus() }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refreshPermissionStatus()
            Task { notificationStatus = await TaskCompletionAnnouncer.shared.authorizationStatus() }
        }
    }

    private var microphoneStatusText: String {
        switch microphoneStatus {
        case .authorized: return "Allowed"
        case .denied: return "Denied"
        case .restricted: return "Restricted"
        case .notDetermined: return "Not requested"
        @unknown default: return "Unknown"
        }
    }

    private var speechStatusText: String {
        switch speechStatus {
        case .authorized: return "Allowed"
        case .denied: return "Denied"
        case .restricted: return "Restricted"
        case .notDetermined: return "Not requested"
        @unknown default: return "Unknown"
        }
    }

    private var contactsStatusText: String {
        switch contactsStatus {
        case .authorized: return "Allowed"
        case .denied: return "Denied"
        case .restricted: return "Restricted"
        case .notDetermined: return "Not requested"
        @unknown default: return "Unknown"
        }
    }

    private var notificationStatusText: String {
        switch notificationStatus {
        case .authorized: return "Allowed"
        case .denied: return "Denied — enable in System Settings"
        case .provisional: return "Allowed (provisional)"
        case .notDetermined: return "Not requested"
        @unknown default: return "Unknown"
        }
    }

    private func permissionRow(_ title: String, status: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(status).foregroundStyle(.secondary)
        }
    }

    private func refreshPermissionStatus() {
        accessibilityTrusted = AXIsProcessTrusted()
        microphoneStatus = AVCaptureDevice.authorizationStatus(for: .audio)
        speechStatus = SFSpeechRecognizer.authorizationStatus()
        contactsStatus = CNContactStore.authorizationStatus(for: .contacts)
    }

    private func requestAccessibilityPermission() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        accessibilityTrusted = AXIsProcessTrustedWithOptions(options)
        if !accessibilityTrusted {
            openPrivacySettings("Privacy_Accessibility")
        }
    }

    private func openNotificationSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=com.yhaddar.YouAI") else { return }
        NSWorkspace.shared.open(url)
    }

    private func openPrivacySettings(_ pane: String) {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)") else { return }
        NSWorkspace.shared.open(url)
    }

    @MainActor
    private func testConnection() async {
        isTestingConnection = true
        defer { isTestingConnection = false }
        do {
            let response = try await FreeLLMAPIClient().send(
                messages: [ProviderMessage(role: "user", content: "Reply with exactly: Assistant connection OK")],
                settings: ProviderSettings(
                    endpoint: endpoint,
                    model: model,
                    apiKey: apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
                ),
                tools: []
            )
            guard let content = response.content, !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw ProviderError.emptyResponse
            }
            let probeTool = ProviderToolDefinition(function: .init(
                name: "assistant_tool_call_probe",
                description: "A capability test. Call this function exactly once when asked to verify tool calling. Do not answer with text instead.",
                parameters: [
                    "type": .string("object"),
                    "properties": .object([:]),
                    "required": .array([]),
                    "additionalProperties": .bool(false)
                ]
            ))
            let probe = try await FreeLLMAPIClient().send(
                messages: [
                    ProviderMessage(role: "system", content: "You are testing OpenAI-compatible function calling. You must call the assistant_tool_call_probe function exactly once. Do not provide a text answer."),
                    ProviderMessage(role: "user", content: "Run the tool-calling capability probe now.")
                ],
                settings: ProviderSettings(
                    endpoint: endpoint,
                    model: model,
                    apiKey: apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
                ),
                tools: [probeTool]
            )
            if probe.toolCalls?.contains(where: { $0.function.name == "assistant_tool_call_probe" }) == true {
                statusMessage = "Connection successful. Chat responses and OpenAI-compatible tool calling are both supported."
            } else {
                statusMessage = "Chat connection successful, but the provider did not return the requested tool call. Local app/file automation may not work with this model or endpoint."
            }
        } catch {
            statusMessage = "Connection failed: \(error.localizedDescription)"
        }
    }
}
