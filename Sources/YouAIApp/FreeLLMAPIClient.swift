import Foundation

struct ProviderMessage: Encodable, Sendable {
    let role: String
    let content: String
}

struct ProviderSettings: Sendable {
    var endpoint: String
    var model: String
}

enum ProviderError: LocalizedError {
    case invalidEndpoint
    case http(Int, String)
    case emptyResponse

    var errorDescription: String? {
        switch self {
        case .invalidEndpoint: return "The FreeLLMAPI Responses endpoint is not a valid URL."
        case let .http(code, message): return "FreeLLMAPI error (HTTP \(code)): \(message)"
        case .emptyResponse: return "FreeLLMAPI returned no text."
        }
    }
}

/// FreeLLMAPI Desktop exposes a local OpenAI-compatible Responses API.
/// Authentication is intentionally omitted to match requires_openai_auth=false.
struct FreeLLMAPIClient {
    func send(messages: [ProviderMessage], settings: ProviderSettings) async throws -> String {
        guard let url = URL(string: settings.endpoint),
              ["https", "http"].contains(url.scheme?.lowercased() ?? ""),
              url.host != nil else {
            throw ProviderError.invalidEndpoint
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 120
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONEncoder().encode(
            ResponsesRequest(model: settings.model.isEmpty ? "auto" : settings.model, input: messages)
        )

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ProviderError.emptyResponse }
        guard (200..<300).contains(http.statusCode) else {
            let body = String(data: data.prefix(1200), encoding: .utf8) ?? "Unknown provider error"
            throw ProviderError.http(http.statusCode, body)
        }

        let decoded = try JSONDecoder().decode(ResponsesResponse.self, from: data)
        if let outputText = decoded.outputText, !outputText.isEmpty { return outputText }
        let pieces = decoded.output.flatMap { $0.content ?? [] }.compactMap { $0.text }
        let result = pieces.joined(separator: "\n")
        guard !result.isEmpty else { throw ProviderError.emptyResponse }
        return result
    }
}

private struct ResponsesRequest: Encodable {
    let model: String
    let input: [ProviderMessage]
}

private struct ResponsesResponse: Decodable {
    struct OutputItem: Decodable {
        struct Content: Decodable {
            let type: String?
            let text: String?
        }
        let content: [Content]?
    }

    let outputText: String?
    let output: [OutputItem]

    enum CodingKeys: String, CodingKey {
        case outputText = "output_text"
        case output
    }
}
