import Foundation

public enum EndpointTransportPolicy {
    /// FreeLLMAPI's local desktop endpoint may use HTTP on loopback only.
    /// Any remote provider must use HTTPS, and credentials must stay in headers.
    public static func allows(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(),
              let host = url.host?.lowercased(),
              url.user == nil,
              url.password == nil else { return false }
        if scheme == "https" { return true }
        return scheme == "http" && host == "127.0.0.1"
    }
}
