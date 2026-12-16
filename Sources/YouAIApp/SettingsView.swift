import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @AppStorage("provider.endpoint") private var endpoint = ""
    @AppStorage("provider.model") private var model = "auto"
    @State private var apiKey = SecureCredentialStore.read()
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var statusMessage: String?

    var body: some View {
        Form {
            Section("AI provider — FreeLLMAPI") {
                TextField("Chat Completions endpoint URL", text: $endpoint)
                    .textFieldStyle(.roundedBorder)
                TextField("Model", text: $model).textFieldStyle(.roundedBorder)
                SecureField("API key (stored in macOS Keychain)", text: $apiKey)
                    .textFieldStyle(.roundedBorder)
                Text("دخل endpoint المتوافق مع OpenAI Chat Completions اللي كيعطيه FreeLLMAPI Desktop. ما تفترضش رابط غير مؤكد.")
                    .font(.caption).foregroundStyle(.secondary)
                Button("Save provider settings") {
                    do {
                        try SecureCredentialStore.save(apiKey)
                        statusMessage = "Settings saved securely."
                    } catch {
                        statusMessage = error.localizedDescription
                    }
                }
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
