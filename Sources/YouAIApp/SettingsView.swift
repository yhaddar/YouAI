import SwiftUI
import ServiceManagement
import ApplicationServices
import AppKit

struct SettingsView: View {
    @AppStorage("provider.endpoint") private var endpoint = "http://127.0.0.1:31415/v1/chat/completions"
    @AppStorage("provider.model") private var model = "auto"
    @AppStorage("voice.speakResponses") private var speakResponses = false
    @AppStorage("voice.language") private var voiceLanguage = "auto"
    @State private var apiKey = SecureCredentialStore.read()
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var isTestingConnection = false
    @State private var accessibilityTrusted = AXIsProcessTrusted()
    @State private var statusMessage: String?

    var body: some View {
        Form {
            Section("AI provider — FreeLLMAPI Desktop") {
                TextField("Chat Completions endpoint", text: $endpoint)
                    .textFieldStyle(.roundedBorder)
                TextField("Model", text: $model).textFieldStyle(.roundedBorder)
                SecureField("Unified API key", text: $apiKey)
                    .textFieldStyle(.roundedBorder)
                HStack {
                    Button("Save API key to macOS Keychain") {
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
                Text("Test connection sends a short prompt to the configured provider. The key is not displayed.") 
                    .font(.caption).foregroundStyle(.secondary)
                Text("Default endpoint: http://127.0.0.1:31415/v1/chat/completions · Model: auto")
                    .font(.caption).foregroundStyle(.secondary)
                Text("For security, HTTP is allowed only for the local 127.0.0.1 service. Remote provider endpoints must use HTTPS.")
                    .font(.caption).foregroundStyle(.secondary)
                Text("Use the unified key from FreeLLMAPI Desktop. YouAI sends it as an Authorization: Bearer header and stores it in Keychain, never in UserDefaults or source code.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Voice") {
                Toggle("Speak assistant responses", isOn: $speakResponses)
                Picker("Speech language (input & output)", selection: $voiceLanguage) {
                    Text("Auto").tag("auto")
                    Text("Arabic").tag("ar")
                    Text("French").tag("fr")
                    Text("English").tag("en")
                }
                Text("Auto uses the macOS system language for on-device speech recognition and detects the reply language for voice output. Manual Arabic, French or English applies to both. If a language lacks on-device recognition support, YouAI will not send microphone audio over the network.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Permissions") {
                HStack {
                    Text("Accessibility")
                    Spacer()
                    Text(accessibilityTrusted ? "Enabled" : "Not enabled")
                        .foregroundStyle(accessibilityTrusted ? Color.green : Color.secondary)
                }
                Button("Open Accessibility Settings") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                        NSWorkspace.shared.open(url)
                    }
                }
                Text("Required only for inspecting and controlling other apps. YouAI asks before each click or text-entry action.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("macOS") {
                Toggle("Launch YouAI at login", isOn: $launchAtLogin)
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
        .padding(20)
        .onAppear { accessibilityTrusted = AXIsProcessTrusted() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            accessibilityTrusted = AXIsProcessTrusted()
        }
    }

    @MainActor
    private func testConnection() async {
        isTestingConnection = true
        defer { isTestingConnection = false }
        do {
            let response = try await FreeLLMAPIClient().send(
                messages: [ProviderMessage(role: "user", content: "Reply with exactly: YouAI connection OK")],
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
            statusMessage = "Connection successful. A model response was received."
        } catch {
            statusMessage = "Connection failed: \(error.localizedDescription)"
        }
    }
}
