import SwiftUI

/// Compact notification bubble displayed only by `AssistantMascot` in
/// the notifying state. Its dimensions are relative to the mascot size.
public struct MascotBubble: View {
    public let text: String
    public let size: CGFloat
    public let palette: MascotPalette

    public init(text: String, size: CGFloat, palette: MascotPalette) {
        self.text = text
        self.size = max(1, size)
        self.palette = palette
    }

    private var bubbleFontSize: CGFloat {
        max(11, size * 0.075)
    }

    public var body: some View {
        HStack(alignment: .center, spacing: 8) {
            envelope
            Text(text)
                .font(.system(size: bubbleFontSize, weight: .medium))
                .foregroundStyle(palette.text)
                .lineLimit(2)
                .truncationMode(.tail)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(maxWidth: size * 0.75, alignment: .leading)
        .background(palette.headFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(palette.accent, lineWidth: 2)
        }
        .overlay(alignment: .bottomLeading) {
            MascotBubbleTail()
                .fill(palette.headFill)
                .frame(width: 14, height: 10)
                .overlay {
                    MascotBubbleTail()
                        .stroke(palette.accent, style: StrokeStyle(lineWidth: 2, lineJoin: .round))
                }
                .offset(x: 12, y: 6)
        }
        .accessibilityElement(children: .combine)
    }

    private var envelope: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .stroke(palette.accent, lineWidth: 1.4)
            Path { path in
                path.move(to: CGPoint(x: 1, y: 1))
                path.addLine(to: CGPoint(x: 7, y: 5.5))
                path.addLine(to: CGPoint(x: 13, y: 1))
            }
            .stroke(palette.accent, style: StrokeStyle(lineWidth: 1.3, lineCap: .round, lineJoin: .round))
        }
        .frame(width: 14, height: 10)
        .accessibilityHidden(true)
    }
}

private struct MascotBubbleTail: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + 1, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + 2))
        path.closeSubpath()
        return path
    }
}
