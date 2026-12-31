import SwiftUI

/// Status pill ("Solved", "3 of 13 tests"), the same in every course. It sits in the content, so it
/// gets a tinted fill, not glass: glass is for the control layer. The text stays in `Theme.text`
/// (>= 10:1 in both themes) with the icon or dot carrying the semantic color.
public struct Pill: View {
    @Environment(\.textScale) private var scale
    private let text: AttributedString
    private let color: Color
    private let symbol: String?

    public init(text: String, color: Color = Theme.secondary, symbol: String? = nil) {
        self.init(AttributedString(text), color: color, symbol: symbol)
    }

    /// With a passage in another typeface, such as a code name.
    public init(_ text: AttributedString, color: Color = Theme.secondary, symbol: String? = nil) {
        self.text = text
        self.color = color
        self.symbol = symbol
    }

    public var body: some View {
        HStack(spacing: 5) {
            if let symbol {
                Image(systemName: symbol)
                    .font(Theme.scaled(10, scale: scale, maxFactor: 1.35, weight: .bold))
                    .foregroundStyle(color)
                    .accessibilityHidden(true)
            } else {
                Circle()
                    .fill(color)
                    .frame(width: 6, height: 6)
                    .accessibilityHidden(true)
            }
            Text(text)
                .foregroundStyle(Theme.text)
        }
        .font(Theme.scaled(11, scale: scale, maxFactor: 1.35, weight: .semibold))
        .monospacedDigit()
        .padding(.horizontal, 9)
        .padding(.vertical, 3)
        .frame(minHeight: 22)
        .background(color.opacity(0.13), in: .capsule)
        .overlay(Capsule().strokeBorder(color.opacity(0.24), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}
