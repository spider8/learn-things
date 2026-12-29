import SwiftUI

public extension EnvironmentValues {
    /// Os códigos curtos do texto não quebram nos espaços (`MarkdownText.joined`). O Shell desliga: lá o
    /// código do texto é o que se copia para o Terminal, e ele não aceita esse espaço.
    @Entry var joinsShortCode = true
}

/// O que o `MarkdownText` e o `RichTextView` desenham do mesmo jeito: o `código` no meio do
/// texto, o parágrafo e a lista com marcadores.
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
            // Um texto que é só um link quebra a linha centralizado.
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct BulletList<Item, Content: View>: View {
    let items: [Item]
    let spacing: CGFloat
    /// Sem fonte, o marcador fica na fonte herdada, como sempre foi no Parsers.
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

    // `.font(nil)` voltaria à fonte padrão, e não à herdada.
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
