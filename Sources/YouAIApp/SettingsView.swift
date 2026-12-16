import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @AppStorage("provider.endpoint") private var endpoint = "http://127.0.0.1:31415/v1/chat/completions"
    @AppStorage("provider.model") private var model = "auto"
    @State private var apiKey = SecureCredentialStore.read()
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var statusMessage: String?

    var body: some View {
        Form {
            Section("AI provider — FreeLLMAPI Desktop") {
                TextField("Chat Completions endpoint", text: $endpoint)
                    .textFieldStyle(.roundedBorder)
                TextField("Model", text: $model).textFieldStyle(.roundedBorder)
                SecureField("Unified API key", text: $apiKey)
                    .textFieldStyle(.roundedBorder)
                Button("Save API key to macOS Keychain") {
                    do {
                        try SecureCredentialStore.save(apiKey)
                        statusMessage = apiKey.isEmpty ? "Saved: API key cleared." : "API key saved securely in Keychain."
                    } catch {
                        statusMessage = error.localizedDescription
                    }
                }
                Text("Default endpoint: http://127.0.0.1:31415/v1/chat/completions · Model: auto")
                    .font(.caption).foregroundStyle(.secondary)
                Text("Use the unified key from FreeLLMAPI Desktop. YouAI sends it as an Authorization: Bearer header and stores it in Keychain, never in UserDefaults or source code.")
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
    }
}
