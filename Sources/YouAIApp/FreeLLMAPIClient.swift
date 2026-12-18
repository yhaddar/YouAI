import Foundation
import Security
import YouAICore

struct ProviderMessage: Codable, Sendable {
    var role: String
    var content: String?
    var toolCalls: [ProviderToolCall]?
    var toolCallID: String?

    enum CodingKeys: String, CodingKey {
        case role, content
        case toolCalls = "tool_calls"
        case toolCallID = "tool_call_id"
    }

    init(role: String, content: String? = nil, toolCalls: [ProviderToolCall]? = nil, toolCallID: String? = nil) {
        self.role = role
        self.content = content
        self.toolCalls = toolCalls
        self.toolCallID = toolCallID
    }
}

struct ProviderToolCall: Codable, Sendable, Identifiable {
    struct Function: Codable, Sendable {
        let name: String
        let arguments: String
    }
    let id: String
    let type: String
    let function: Function
}

struct ProviderSettings: Sendable {
    var endpoint: String
    var model: String
    var apiKey: String
}

enum ProviderError: LocalizedError {
    case invalidEndpoint
    case insecureRemoteEndpoint
    case missingAPIKey
    case http(Int, String)
    case emptyResponse

    var errorDescription: String? {
        switch self {
        case .invalidEndpoint: return "The configured OpenAI-compatible Chat Completions endpoint is not a valid URL."
        case .insecureRemoteEndpoint: return "Remote API endpoints must use HTTPS. Plain HTTP is allowed only for the local 127.0.0.1 service."
        case .missingAPIKey: return "Add your provider API key in Settings → API Key."
        case let .http(code, message): return "FreeLLMAPI error (HTTP \(code)): \(message)"
        case .emptyResponse: return "The configured provider returned no response."
        }
    }
}

struct ProviderToolDefinition: Encodable, Sendable {
    struct Function: Encodable, Sendable {
        let name: String
        let description: String
        let parameters: [String: JSONSchemaValue]
    }
    let type = "function"
    let function: Function
}

enum JSONSchemaValue: Encodable, Sendable {
    case string(String)
    case object([String: JSONSchemaValue])
    case array([JSONSchemaValue])
    case bool(Bool)

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case let .string(value): try container.encode(value)
        case let .object(value): try container.encode(value)
        case let .array(value): try container.encode(value)
        case let .bool(value): try container.encode(value)
        }
    }
}

struct FreeLLMAPIClient {
    func send(
        messages: [ProviderMessage],
        settings: ProviderSettings,
        tools: [ProviderToolDefinition]
    ) async throws -> ProviderMessage {
        guard let url = URL(string: settings.endpoint) else {
            throw ProviderError.invalidEndpoint
        }
        guard EndpointTransportPolicy.allows(url) else {
            if url.scheme?.lowercased() == "http", url.host?.lowercased() != "127.0.0.1" {
                throw ProviderError.insecureRemoteEndpoint
            }
            throw ProviderError.invalidEndpoint
        }
        guard !settings.apiKey.isEmpty else { throw ProviderError.missingAPIKey }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 90
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(settings.apiKey)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONEncoder().encode(
            ChatCompletionRequest(
                model: settings.model.isEmpty ? "auto" : settings.model,
                messages: messages,
                tools: tools,
                toolChoice: "auto",
                parallelToolCalls: false
            )
        )

        var responseData: Data?
        var httpResponse: HTTPURLResponse?
        for attempt in 0..<3 {
            do {
                let (data, response) = try await URLSession.shared.data(for: request)
                guard let http = response as? HTTPURLResponse else { throw ProviderError.emptyResponse }
                if [429, 500, 502, 503, 504].contains(http.statusCode), attempt < 2 {
                    let serverDelay = Double(http.value(forHTTPHeaderField: "Retry-After") ?? "")
                    let delay = min(max(serverDelay ?? Double(attempt + 1), 0.5), 5.0)
                    try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                    continue
                }
                responseData = data
                httpResponse = http
                break
            } catch {
                if Task.isCancelled { throw CancellationError() }
                let retryableCodes: Set<URLError.Code> = [
                    .timedOut, .cannotConnectToHost, .networkConnectionLost,
                    .notConnectedToInternet, .dnsLookupFailed
                ]
                if let urlError = error as? URLError,
                   retryableCodes.contains(urlError.code),
                   attempt < 2 {
                    try await Task.sleep(nanoseconds: UInt64(Double(attempt + 1) * 750_000_000))
                    continue
                }
                throw error
            }
        }

        guard let data = responseData, let http = httpResponse else {
            throw ProviderError.emptyResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            let body = String(data: data.prefix(1200), encoding: .utf8) ?? "Unknown provider error"
            throw ProviderError.http(http.statusCode, body)
        }

        let decoded = try JSONDecoder().decode(ChatCompletionResponse.self, from: data)
        guard let message = decoded.choices.first?.message else { throw ProviderError.emptyResponse }
        return message
    }
}

private struct ChatCompletionRequest: Encodable {
    let model: String
    let messages: [ProviderMessage]
    let tools: [ProviderToolDefinition]
    let toolChoice: String
    let parallelToolCalls: Bool

    enum CodingKeys: String, CodingKey {
        case model, messages, tools
        case toolChoice = "tool_choice"
        case parallelToolCalls = "parallel_tool_calls"
    }
}

private struct ChatCompletionResponse: Decodable {
    struct Choice: Decodable {
        let message: ProviderMessage
    }
    let choices: [Choice]
}

enum SecureCredentialStore {
    private static let service = "com.yhaddar.YouAI"
    private static let account = "freellmapi-unified-key"

    static func read() -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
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
        let identity: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        guard !value.isEmpty else {
            let status = SecItemDelete(identity as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else {
                throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
            }
            return
        }

        let attributes: [String: Any] = [kSecValueData as String: Data(value.utf8)]
        let updateStatus = SecItemUpdate(identity as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess { return }
        guard updateStatus == errSecItemNotFound else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(updateStatus))
        }

        var item = identity
        item[kSecValueData as String] = Data(value.utf8)
        let addStatus = SecItemAdd(item as CFDictionary, nil)
        guard addStatus == errSecSuccess else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(addStatus))
        }
    }
}
