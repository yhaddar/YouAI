import SwiftUI

private struct ChatMessage: Identifiable {
    let id = UUID()
    let role: Role
    let text: String
    enum Role { case user, assistant, error }
}

@MainActor
final class ChatViewModel: ObservableObject {
    @Published var draft = ""
    @Published private(set) var messages: [ChatMessage] = [
        ChatMessage(role: .assistant, text: "Salam! أنا YouAI. كتب ليا شنو بغيتي ندير.")
    ]
    @Published private(set) var isThinking = false
    @Published var errorMessage: String?

    private let client = FreeLLMAPIClient()

    func send() { send(text: draft) }

    func send(text suppliedText: String) {
        let text = suppliedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isThinking else { return }
        if suppliedText == draft { draft = "" }
        messages.append(ChatMessage(role: .user, text: text))
        isThinking = true
        Task {
            defer { isThinking = false }
            do {
                let settings = ProviderSettings(
                    endpoint: UserDefaults.standard.string(forKey: "provider.endpoint") ?? "http://127.0.0.1:31415/v1/responses",
                    model: UserDefaults.standard.string(forKey: "provider.model") ?? "auto"
                )
                let answer = try await client.send(message: text, settings: settings)
                messages.append(ChatMessage(role: .assistant, text: answer))
            } catch {
                errorMessage = error.localizedDescription
                messages.append(ChatMessage(role: .error, text: error.localizedDescription))
            }
        }
    }
}

struct ChatView: View {
    @StateObject private var model = ChatViewModel()
    @StateObject private var speech = PushToTalkManager()
    @State private var showingSettings = false

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        ForEach(model.messages) { message in
                            messageBubble(message).id(message.id)
                        }
                        if model.isThinking {
                            HStack(spacing: 8) {
                                ProgressView().controlSize(.small)
                                Text("YouAI كاتفكر...").font(.caption).foregroundStyle(.secondary)
                            }.padding(.horizontal, 14)
                        }
                    }.padding()
                }
                .onChange(of: model.messages.count) { _, _ in
                    if let last = model.messages.last { withAnimation { proxy.scrollTo(last.id, anchor: .bottom) } }
                }
            }
            if let status = speech.statusMessage {
                Text(status).font(.caption).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 14).padding(.top, 6)
            }
            composer
        }
        .background(.regularMaterial)
        .sheet(isPresented: $showingSettings) { SettingsView().frame(width: 520, height: 420) }
        .frame(minWidth: 340, minHeight: 440)
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(.blue.gradient).frame(width: 42, height: 42)
                Image(systemName: "sparkles").font(.system(size: 20, weight: .semibold)).foregroundStyle(.white)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("YouAI").font(.headline)
                Text(model.isThinking ? "Thinking" : "Ready").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button { showingSettings = true } label: { Image(systemName: "gearshape") }
                .buttonStyle(.plain).help("Settings")
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .background(.ultraThinMaterial)
    }

    @ViewBuilder private func messageBubble(_ message: ChatMessage) -> some View {
        HStack {
            if message.role == .user { Spacer(minLength: 36) }
            Text(message.text)
                .textSelection(.enabled)
                .padding(12)
                .foregroundStyle(message.role == .error ? Color.red : Color.primary)
                .background(message.role == .user ? Color.accentColor.opacity(0.14) : Color.secondary.opacity(0.10))
                .clipShape(RoundedRectangle(cornerRadius: 14))
            if message.role != .user { Spacer(minLength: 20) }
        }
    }

    private var composer: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Button {
                speech.toggle { transcript in model.send(text: transcript) }
            } label: {
                Image(systemName: speech.isRecording ? "stop.circle.fill" : "mic.circle")
                    .font(.system(size: 27))
                    .foregroundStyle(speech.isRecording ? Color.red : Color.secondary)
            }
            .buttonStyle(.plain)
            .help(speech.isRecording ? "Stop recording" : "Push to Talk")
            TextField("كتب رسالة لـ YouAI...", text: $model.draft, axis: .vertical)
                .textFieldStyle(.plain).lineLimit(1...4)
                .onSubmit { model.send() }
            Button(action: model.send) {
                Image(systemName: "arrow.up.circle.fill").font(.system(size: 28))
            }
            .buttonStyle(.plain)
            .disabled(model.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || model.isThinking)
        }
        .padding(12)
        .background(.ultraThinMaterial)
    }
}
