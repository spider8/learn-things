import SwiftUI

public extension EnvironmentValues {
    /// Short code spans in the text don't break at spaces (`MarkdownText.joined`). Shell turns it
    /// off: there they are commands, which read well split at a space.
    @Entry var joinsShortCode = true
}

/// What `MarkdownText` and `RichTextView` draw the same way: inline `código`, the paragraph and the
/// bulleted list.
extension AttributeContainer {
    static func codeSpan(size: CGFloat) -> AttributeContainer {
        var span = AttributeContainer()
        span.font = .system(size: size, design: .monospaced)
        span.backgroundColor = Theme.inlineCode
        span.foregroundColor = Theme.text
        return span
    }
}

struct ProseText: View {
    @Environment(\.searchHighlight) private var highlight
    let text: AttributedString
    let color: Color
    let lineSpacing: CGFloat

    var body: some View {
        Text(text.highlighting(highlight))
            .foregroundStyle(color)
            .lineSpacing(lineSpacing)
            // Text that is just a link wraps centered.
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct BulletList<Item, Content: View>: View {
    let items: [Item]
    let spacing: CGFloat
    /// Without a font, the bullet keeps the inherited one, as it always did in Parsers.
    let bulletFont: Font?
    @ViewBuilder let content: (Item) -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    bullet.foregroundStyle(Theme.secondary).accessibilityHidden(true)
                    content(item)
                }
            }
        }
    }

    // `.font(nil)` would go back to the default font, not the inherited one.
    @ViewBuilder private var bullet: some View {
        if let bulletFont { Text("•").font(bulletFont) } else { Text("•") }
    }
}

struct NumberedList<Item, Content: View>: View {
    let items: [Item]
    let spacing: CGFloat
    let size: CGFloat
    let design: Font.Design
    @ViewBuilder let content: (Item) -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(verbatim: "\(index + 1).")
                        .font(.system(size: size, weight: .semibold, design: design).monospacedDigit())
                        .foregroundStyle(Theme.secondary)
                        .frame(minWidth: size * 1.35, alignment: .trailing)
                    content(item)
                }
            }
        }
    }
}
