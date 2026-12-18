import AVFoundation
import Combine
import NaturalLanguage
import Foundation

@MainActor
final class SpeechOutputManager: ObservableObject {
    static let shared = SpeechOutputManager()
    private let synthesizer = AVSpeechSynthesizer()

    func speak(_ text: String, language preference: String) {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }

        synthesizer.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: String(cleaned.prefix(4_000)))
        let language = resolvedLanguage(for: cleaned, preference: preference)
        utterance.voice = AVSpeechSynthesisVoice(language: language)
        synthesizer.speak(utterance)
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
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
