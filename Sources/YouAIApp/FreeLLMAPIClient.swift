import Foundation
import Security

struct ProviderSettings: Sendable {
    var endpoint: String
    var model: String
    var apiKey: String
}

enum ProviderError: LocalizedError {
    case missingEndpoint
    case invalidEndpoint
    case http(Int, String)
    case emptyResponse

    var errorDescription: String? {
        switch self {
        case .missingEndpoint: return "Set the FreeLLMAPI chat-completions endpoint in Settings."
        case .invalidEndpoint: return "The provider endpoint is not a valid HTTPS or HTTP URL."
        case let .http(code, message): return "Provider error (HTTP \(code)): \(message)"
        case .emptyResponse: return "The provider returned an empty response."
        }
    }
}

struct FreeLLMAPIClient {
    func send(message: String, settings: ProviderSettings) async throws -> String {
        guard !settings.endpoint.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ProviderError.missingEndpoint
        }
        guard let url = URL(string: settings.endpoint), ["https", "http"].contains(url.scheme?.lowercased() ?? "") else {
            throw ProviderError.invalidEndpoint
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 90
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !settings.apiKey.isEmpty {
            request.setValue("Bearer \(settings.apiKey)", forHTTPHeaderField: "Authorization")
        }

        let payload = ChatCompletionRequest(
            model: settings.model.isEmpty ? "auto" : settings.model,
            messages: [.init(role: "user", content: message)],
            stream: false
        )
        request.httpBody = try JSONEncoder().encode(payload)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ProviderError.emptyResponse }
        guard (200..<300).contains(http.statusCode) else {
            let body = String(data: data.prefix(1200), encoding: .utf8) ?? "Unknown provider error"
            throw ProviderError.http(http.statusCode, body)
        }
        let decoded = try JSONDecoder().decode(ChatCompletionResponse.self, from: data)
        guard let text = decoded.choices.first?.message.content, !text.isEmpty else {
            throw ProviderError.emptyResponse
        }
        return text
    }
}

private struct ChatCompletionRequest: Encodable {
    struct Message: Encodable { let role: String; let content: String }
    let model: String
    let messages: [Message]
    let stream: Bool
}

private struct ChatCompletionResponse: Decodable {
    struct Choice: Decodable {
        struct Message: Decodable { let content: String? }
        let message: Message
    }
    let choices: [Choice]
}

enum SecureCredentialStore {
    private static let service = "com.yhaddar.YouAI"

    static func read() -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: "provider-api-key",
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let value = String(data: data, encoding: .utf8) else { return "" }
        return value
    }

    static func save(_ value: String) throws {
        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: "provider-api-key"
        ]
        SecItemDelete(base as CFDictionary)
        guard !value.isEmpty else { return }
        var item = base
        item[kSecValueData as String] = Data(value.utf8)
        let status = SecItemAdd(item as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
    }
}
