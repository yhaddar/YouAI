import SwiftUI

private enum MascotMood {
    case greeting, thinking, working, awaitingApproval, success, error, idle

    var symbol: String {
        switch self {
        case .greeting: return "hand.wave.fill"
        case .thinking: return "brain.head.profile"
        case .working: return "gearshape.2.fill"
        case .awaitingApproval: return "hand.raised.fill"
        case .success: return "face.smiling"
        case .error: return "exclamationmark.bubble.fill"
        case .idle: return "moon.zzz.fill"
        }
    }

    var title: String {
        switch self {
        case .greeting: return "Here for you"
        case .thinking: return "Thinking"
        case .working: return "Working"
        case .awaitingApproval: return "Waiting for approval"
        case .success: return "Done"
        case .error: return "Needs attention"
        case .idle: return "Ready"
        }
    }
}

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
    @Published private(set) var mood: MascotMood = .greeting

    private let client = FreeLLMAPIClient()
    private var conversation: [ProviderMessage] = []

    func send() { send(text: draft) }

    func send(text suppliedText: String) {
        let text = suppliedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isThinking else { return }
        if suppliedText == draft { draft = "" }
        messages.append(ChatMessage(role: .user, text: text))
        conversation.append(ProviderMessage(role: "user", content: text))
        mood = .thinking
        isThinking = true
        Task {
            defer { isThinking = false }
            do {
                let settings = ProviderSettings(
                    endpoint: UserDefaults.standard.string(forKey: "provider.endpoint") ?? "http://127.0.0.1:31415/v1/responses",
                    model: UserDefaults.standard.string(forKey: "provider.model") ?? "auto"
                )
                let answer = try await client.send(messages: conversation, settings: settings)
                conversation.append(ProviderMessage(role: "assistant", content: answer))
                messages.append(ChatMessage(role: .assistant, text: answer))
                mood = .success
            } catch {
                errorMessage = error.localizedDescription
                messages.append(ChatMessage(role: .error, text: error.localizedDescription))
                mood = .error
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
                Image(systemName: model.mood.symbol)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(.white)
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.pulse, options: .repeating, isActive: model.isThinking)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("YouAI").font(.headline)
                Text(model.isThinking ? "Thinking" : model.mood.title).font(.caption).foregroundStyle(.secondary)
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
