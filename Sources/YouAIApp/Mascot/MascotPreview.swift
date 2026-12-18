import SwiftUI

/// Interactive showcase for all mascot states and the menu-bar rendering.
public struct MascotPreview: View {
    @State private var selectedState: AssistantState = .idle
    @State private var isDark = false
    @State private var autoPlay = false
    @State private var messageText = "You have a new message."
    @State private var bubbleText: String?
    @State private var audioLevel = 0.35
    @State private var useAudioLevel = true
    @State private var mouthTapCount = 0
    @State private var notificationTask: Task<Void, Never>?

    private let autoPlayStates = AssistantState.allCases

    public init() {}

    public var body: some View {
        VStack(spacing: 18) {
            HStack {
                Text("YouAI Robot Cat")
                    .font(.system(size: 19, weight: .bold))
                Spacer()
                Toggle("Dark", isOn: $isDark)
                    .toggleStyle(.switch)
                    .fixedSize()
            }

            AssistantMascot(
                state: selectedState,
                size: 240,
                bubbleText: bubbleText,
                audioLevel: useAudioLevel && (selectedState == .speaking || selectedState == .notifying) ? Float(audioLevel) : nil,
                onMouthTap: { mouthTapCount += 1 },
                onFinished: {
                    if selectedState == .done {
                        selectedState = .idle
                    }
                }
            )
            .frame(maxWidth: .infinity)
            .frame(height: 260)

            Picker("State", selection: $selectedState) {
                ForEach(AssistantState.allCases, id: \.self) { state in
                    Text(state.rawValue.capitalized).tag(state)
                }
            }
            .pickerStyle(.menu)

            HStack(spacing: 12) {
                Button(autoPlay ? "Stop auto-play" : "Auto-play states") {
                    autoPlay.toggle()
                }
                .buttonStyle(.borderedProminent)

                Text("Mouth taps: \(mouthTapCount)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer()
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Notification demo")
                    .font(.system(size: 13, weight: .semibold))
                HStack {
                    TextField("Message to announce", text: $messageText)
                        .textFieldStyle(.roundedBorder)
                    Button("Send message", action: showNotification)
                        .buttonStyle(.bordered)
                        .disabled(messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Toggle("Drive speaking mouth with audio level", isOn: $useAudioLevel)
                HStack {
                    Text("Audio level")
                    Slider(value: $audioLevel, in: 0...1)
                    Text(audioLevel, format: .percent.precision(.fractionLength(0)))
                        .monospacedDigit()
                        .frame(width: 42, alignment: .trailing)
                }
                .disabled(!useAudioLevel)
            }

            Divider()

            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Menu bar")
                        .font(.system(size: 12, weight: .semibold))
                    Text("22 pt template icon")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                MascotMenuBarIcon(state: selectedState)
                    .frame(width: 22, height: 22)
            }
            .padding(.horizontal, 2)
        }
        .padding(22)
        .frame(minWidth: 390, idealWidth: 430, minHeight: 620)
        .background(Color(nsColor: .windowBackgroundColor))
        .preferredColorScheme(isDark ? .dark : .light)
        .task(id: autoPlay) {
            guard autoPlay else { return }
            while !Task.isCancelled {
                for state in autoPlayStates {
                    selectedState = state
                    if state == .notifying {
                        bubbleText = "A new notification arrived."
                    } else {
                        bubbleText = nil
                    }
                    try? await Task.sleep(nanoseconds: 1_250_000_000)
                    if Task.isCancelled { return }
                }
            }
        }
        .onDisappear {
            notificationTask?.cancel()
        }
    }

    private func showNotification() {
        notificationTask?.cancel()
        bubbleText = messageText
        selectedState = .notifying
        notificationTask = Task {
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            guard !Task.isCancelled else { return }
            selectedState = .idle
            bubbleText = nil
        }
    }
}

#Preview("YouAI Robot Cat") {
    MascotPreview()
}
