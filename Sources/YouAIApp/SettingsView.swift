import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @AppStorage("provider.endpoint") private var endpoint = "http://127.0.0.1:31415/v1/responses"
    @AppStorage("provider.model") private var model = "auto"
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var statusMessage: String?

    var body: some View {
        Form {
            Section("AI provider — FreeLLMAPI Desktop") {
                TextField("Responses API endpoint", text: $endpoint)
                    .textFieldStyle(.roundedBorder)
                TextField("Model", text: $model).textFieldStyle(.roundedBorder)
                Text("Default: http://127.0.0.1:31415/v1/responses · Model: auto")
                    .font(.caption).foregroundStyle(.secondary)
                Text("YouAI connects to the local FreeLLMAPI Desktop service. It does not send an OpenAI Authorization header, matching your existing requires_openai_auth=false setup.")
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
