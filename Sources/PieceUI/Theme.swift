import LearnCore
import LearnUI
import SwiftUI

/// What the piece courses' theme has of its own; the common parts are in LearnUI's `Theme`.
extension Theme {
    /// Tint of the primary buttons: the accent color chosen in System Settings.
    package static let accent = Color.accentColor
    package static func screenTitle(_ scale: CGFloat) -> Font {
        Theme.scaled(22, scale: scale, maxFactor: 1.45, weight: .bold)
    }
}

/// A screen or panel with no content yet: a symbol, one line of title, and up to three of explanation.
package struct EmptyState: View {
    @Environment(\.textScale) private var scale
    let symbol: String
    let title: String
    let text: String

    package init(symbol: String, title: String, text: String) {
        self.symbol = symbol
        self.title = title
        self.text = text
    }

    package var body: some View {
        // In a short or narrow panel the explanation doesn't fit: it scrolls, instead of coming out
        // with an ellipsis.
        ViewThatFits(in: .vertical) {
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
            ScrollView { content.frame(maxWidth: .infinity) }.verticalScrollFade()
        }
        .accessibilityElement(children: .combine)
    }

    private var content: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 24))
                .foregroundStyle(Theme.tertiary)
                .padding(.bottom, 4)
                .accessibilityHidden(true)
            Text(title)
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.45, weight: .semibold))
                .foregroundStyle(Theme.text)
                .multilineTextAlignment(.center)
            Text(text)
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.45))
                .foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .frame(maxWidth: 320)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(24)
    }
}

/// The piece courses' Markdown: code comes out colored in the block's language, centered in a box
/// with clear horizontal scrolling, and a `figure` block comes out as the course's drawing.
extension MarkdownText {
    package init(text: String, size: CGFloat = 14, color: Color = Theme.prose, design: Font.Design = .default, leading: CGFloat = 0.25) {
        self.init(text: text, size: size, color: color, design: design, leading: leading) { info, body, size in
            FencedBlock(info: info, text: body, size: size)
        }
    }
}

/// Read-only code, colored and centered in the box, with the lines aligned with each other.
package struct CodeBox: View {
    let code: String
    /// What follows the backticks: `ts`, `sql`, `html`, `text`.
    let language: String
    /// The font size of the surrounding text, already scaled.
    let size: CGFloat
    var padding: CGFloat = 12

    package init(code: String, language: String, size: CGFloat, padding: CGFloat = 12) {
        self.code = code
        self.language = language
        self.size = size
        self.padding = padding
    }

    package var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        CodeScroll(code, size: max(size * 0.76, Theme.minimumSize + 1), padding: padding, centered: true) {
            CodePalette.attributed(code, language: language, size: $0)
        }
        .background(Theme.fill, in: shape)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Theme.hairline))
    }
}

/// A piece's golden rules, numbered.
package struct RulesBox: View {
    @Environment(\.textScale) private var scale
    @Environment(\.appLanguage) private var lang
    let rules: [String]

    package init(rules: [String]) {
        self.rules = rules
    }

    package var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            LabelText(rules.count == 4 ? lang.t("The four rules", "As quatro regras") : lang.t("The rules", "As regras"))
            ForEach(Array(rules.enumerated()), id: \.offset) { i, rule in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(i + 1).").fontWeight(.bold)
                    Text(MarkdownText.attributed(rule, size: 12 * scale))
                }
                .font(.system(size: 12 * scale))
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(radius: Theme.innerRadius)
    }
}
