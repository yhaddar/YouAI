import AVFoundation
import Combine
import NaturalLanguage
import Foundation

extension Notification.Name {
    static let youAISpeechStarted = Notification.Name("YouAI.SpeechStarted")
    static let youAISpeechEnded = Notification.Name("YouAI.SpeechEnded")
    static let youAINotificationStarted = Notification.Name("YouAI.NotificationStarted")
    static let youAINotificationEnded = Notification.Name("YouAI.NotificationEnded")
}

@MainActor
final class SpeechOutputManager: ObservableObject {
    static let shared = SpeechOutputManager()
    private let synthesizer = AVSpeechSynthesizer()
    private var speechEndTask: Task<Void, Never>?
    private var isNotificationSpeech = false

    func speak(_ text: String, language preference: String, isNotification: Bool = false) {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }

        stop()
        isNotificationSpeech = isNotification
        NotificationCenter.default.post(name: .youAISpeechStarted, object: nil)
        if isNotification {
            NotificationCenter.default.post(name: .youAINotificationStarted, object: String(cleaned.prefix(180)))
        }
        let duration = min(max(Double(cleaned.count) / 13.0, 1.0), 45.0)
        speechEndTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
            guard !Task.isCancelled else { return }
            NotificationCenter.default.post(name: .youAISpeechEnded, object: nil)
            if self?.isNotificationSpeech == true {
                NotificationCenter.default.post(name: .youAINotificationEnded, object: nil)
                self?.isNotificationSpeech = false
            }
            self?.speechEndTask = nil
        }
        let utterance = AVSpeechUtterance(string: String(cleaned.prefix(4_000)))
        let language = resolvedLanguage(for: cleaned, preference: preference)
        utterance.voice = AVSpeechSynthesisVoice(language: language)
        synthesizer.speak(utterance)
    }

    func stop() {
        speechEndTask?.cancel()
        speechEndTask = nil
        synthesizer.stopSpeaking(at: .immediate)
        NotificationCenter.default.post(name: .youAISpeechEnded, object: nil)
        if isNotificationSpeech {
            NotificationCenter.default.post(name: .youAINotificationEnded, object: nil)
            isNotificationSpeech = false
        }
    }

    private func resolvedLanguage(for text: String, preference: String) -> String {
        switch preference {
        case "ar": return AVSpeechSynthesisVoice(language: "ar-MA") != nil ? "ar-MA" : "ar"
        case "fr": return "fr-FR"
        case "en": return "en-US"
        default:
            if text.range(of: #"[\u0600-\u06FF]"#, options: .regularExpression) != nil {
                return AVSpeechSynthesisVoice(language: "ar-MA") != nil ? "ar-MA" : "ar"
            }
            let recognizer = NLLanguageRecognizer()
            recognizer.processString(text)
            switch recognizer.dominantLanguage?.rawValue {
            case "fr": return "fr-FR"
            case "ar": return "ar"
            default: return "en-US"
            }
        }
    }
}
