import SwiftUI

/// State-aware colors for the robot-cat mascot.
public struct MascotPalette {
    public let accent: Color
    public let headFill: Color
    public let text: Color
    public let tongue: Color

    public init(state: AssistantState, colorScheme: ColorScheme) {
        let dark = colorScheme == .dark
        switch state {
        case .idle, .thinking, .searching, .speaking:
            accent = Color(hex: dark ? 0xAFA9EC : 0x7F77DD)
        case .listening:
            accent = Color(hex: dark ? 0x85B7EB : 0x378ADD)
        case .working, .done:
            accent = Color(hex: dark ? 0x5DCAA5 : 0x1D9E75)
        case .notifying:
            accent = Color(hex: dark ? 0xF0997B : 0xD85A30)
        case .waiting:
            accent = Color(hex: dark ? 0xFAC775 : 0xEF9F27)
        case .error:
            accent = Color(hex: dark ? 0xF09595 : 0xE24B4A)
        }
        headFill = Color(hex: dark ? 0x2B2B2B : 0xFFFFFF)
        text = Color(hex: dark ? 0xEEEEEE : 0x222222)
        tongue = Color(hex: 0xED93B1)
    }
}

internal extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}
