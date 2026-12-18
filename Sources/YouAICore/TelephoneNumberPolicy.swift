import Foundation

public enum TelephoneNumberPolicy {
    /// Normalize a contact phone number without guessing a country code.
    /// Accepts ASCII digits and common separators; preserves one leading plus.
    public static func normalize(_ rawValue: String) -> String? {
        let value = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }

        let hasLeadingPlus = value.first == "+"
        let body = hasLeadingPlus ? String(value.dropFirst()) : value
        guard !body.contains("+") else { return nil }
        guard body.allSatisfy({ character in
            (character.isASCII && character.isNumber) ||
            ["-", "(", ")", " ", ".", "/"].contains(character)
        }) else {
            return nil
        }

        let digits = String(body.filter { $0.isASCII && $0.isNumber })
        guard (7...15).contains(digits.count) else { return nil }
        return (hasLeadingPlus ? "+" : "") + digits
    }
}
