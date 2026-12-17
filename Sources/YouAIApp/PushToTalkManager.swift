@preconcurrency import AVFoundation
@preconcurrency import Speech
import SwiftUI

@MainActor
final class PushToTalkManager: ObservableObject {
    @Published private(set) var isRecording = false
    @Published private(set) var isStarting = false
    @Published private(set) var isProcessing = false
    @Published private(set) var statusMessage: String?

    private let audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var startTask: Task<Void, Never>?
    private var latestTranscript = ""
    private var audioTapInstalled = false
    private var onFinalTranscript: ((String) -> Void)?

    func toggle(language: String, onTranscript: @escaping (String) -> Void) {
        if isRecording {
            stop()
        } else if !isStarting && !isProcessing {
            start(language: language, onTranscript: onTranscript)
        }
    }

    func cancel() {
        startTask?.cancel()
        startTask = nil
        recognitionTask?.cancel()
        recognitionTask = nil
        tearDownAudio()
        isProcessing = false
        latestTranscript = ""
        onFinalTranscript = nil
        statusMessage = nil
    }

    func stop() {
        guard isRecording else { return }
        if audioEngine.isRunning { audioEngine.stop() }
        removeAudioTapIfNeeded()
        recognitionRequest?.endAudio()
        isRecording = false
        isProcessing = true
        statusMessage = "Processing voice input…"
    }

    private func start(language: String, onTranscript: @escaping (String) -> Void) {
        guard !isRecording, !isStarting, !isProcessing else { return }
        isStarting = true
        statusMessage = "Requesting microphone and speech permissions…"
        latestTranscript = ""
        onFinalTranscript = onTranscript

        let candidateLocales: [String]
        switch language {
        case "ar": candidateLocales = ["ar-MA", "ar"]
        case "fr": candidateLocales = ["fr-FR", "fr"]
        case "en": candidateLocales = ["en-US", "en"]
        default:
            let current = Locale.current.identifier
            candidateLocales = current.lowercased().hasPrefix("ar")
                ? [current, "ar-MA", "ar"]
                : [current]
        }
        let speechRecognizer = candidateLocales
            .compactMap { SFSpeechRecognizer(locale: Locale(identifier: $0)) }
            .first { $0.isAvailable && $0.supportsOnDeviceRecognition }
        guard let speechRecognizer else {
            finishWithoutRecording(message: "No on-device speech recognition voice is available for the selected language on this Mac. YouAI will not send microphone audio to Apple.")
            return
        }

        startTask = Task {
            guard await requestMicrophonePermission() else {
                finishWithoutRecording(message: "Microphone permission denied. Enable it in System Settings → Privacy & Security → Microphone.")
                startTask = nil
                return
            }
            guard !Task.isCancelled else {
                finishWithoutRecording(message: "Voice capture cancelled.")
                startTask = nil
                return
            }
            guard await requestSpeechPermission() else {
                finishWithoutRecording(message: "Speech Recognition permission denied. Enable it in System Settings → Privacy & Security → Speech Recognition.")
                startTask = nil
                return
            }
            guard !Task.isCancelled else {
                finishWithoutRecording(message: "Voice capture cancelled.")
                startTask = nil
                return
            }
            do {
                try beginRecognition(using: speechRecognizer)
            } catch {
                finishWithoutRecording(message: "Could not start recording: \(error.localizedDescription)")
                tearDownAudio()
            }
            startTask = nil
        }
    }

    private func beginRecognition(using recognizer: SFSpeechRecognizer) throws {
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = true
        recognitionRequest = request

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1_024, format: format) { buffer, _ in
            request.append(buffer)
        }
        audioTapInstalled = true

        audioEngine.prepare()
        try audioEngine.start()
        isStarting = false
        isRecording = true
        statusMessage = "Recording — press the microphone again to finish."

        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            let transcript = result?.bestTranscription.formattedString
            let isFinal = result?.isFinal ?? false
            let errorText = error?.localizedDescription
            Task { @MainActor [weak self] in
                guard let self else { return }
                if let transcript { self.latestTranscript = transcript }
                if isFinal || errorText != nil {
                    let finalText = self.latestTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
                    self.tearDownAudio()
                    self.recognitionTask = nil
                    self.isProcessing = false
                    self.statusMessage = errorText
                    if !finalText.isEmpty {
                        self.onFinalTranscript?(finalText)
                    } else if errorText == nil {
                        self.statusMessage = "No speech was detected. Try again."
                    }
                    self.onFinalTranscript = nil
                }
            }
        }
    }

    private func finishWithoutRecording(message: String) {
        isStarting = false
        isProcessing = false
        isRecording = false
        statusMessage = message
        onFinalTranscript = nil
    }

    private func tearDownAudio() {
        if audioEngine.isRunning { audioEngine.stop() }
        removeAudioTapIfNeeded()
        recognitionRequest = nil
        isRecording = false
        isStarting = false
    }

    private func removeAudioTapIfNeeded() {
        guard audioTapInstalled else { return }
        audioEngine.inputNode.removeTap(onBus: 0)
        audioTapInstalled = false
    }

    private func requestMicrophonePermission() async -> Bool {
        await withCheckedContinuation { continuation in
            AVCaptureDevice.requestAccess(for: .audio) { granted in
                continuation.resume(returning: granted)
            }
        }
    }

    private func requestSpeechPermission() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }
}
