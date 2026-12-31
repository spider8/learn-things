import LearnCore
import SwiftUI

/// The numbers in which the text of the SQL and Parsers guides differs. Each course keeps its own
/// in `Theme.richText`.
public struct RichTextStyle: Sendable {
    /// Space between blocks, line spacing and space between list items, as fractions of the font size.
    public var paragraphGap: CGFloat
    public var leading: CGFloat
    public var itemGap: CGFloat
    /// The weight of `<b>`.
    public var bold: Font.Weight
    /// The list bullet at the text's size and font; without this, in the inherited font.
    public var sizedBullet: Bool

    public init(paragraphGap: CGFloat, leading: CGFloat, itemGap: CGFloat, bold: Font.Weight, sizedBullet: Bool) {
        self.paragraphGap = paragraphGap
        self.leading = leading
        self.itemGap = itemGap
        self.bold = bold
        self.sizedBullet = sizedBullet
    }
}

/// The `RichText` blocks (the HTML of the SQL and Parsers guides) with the reading panel's
/// typography: serif for text, monospace for code. The code block belongs to each course, with its
/// highlighting; each course has an `init` without `code:` that passes it.
public struct RichTextView: View {
    @Environment(\.searchHighlight) private var highlight
    let blocks: [RichBlock]
    let size: CGFloat
    let color: Color
    /// Serif for running text; the system font for legends and interface notes.
    let design: Font.Design
    /// The chapter's lede: all in italics, except lists.
    let italic: Bool
    let style: RichTextStyle
    let code: (String) -> AnyView

    public init<Code: View>(
        blocks: [RichBlock], size: CGFloat, color: Color, design: Font.Design = .serif, italic: Bool = false,
        style: RichTextStyle, @ViewBuilder code: @escaping (String) -> Code
    ) {
        self.blocks = blocks
        self.size = size
        self.color = color
        self.design = design
        self.italic = italic
        self.style = style
        self.code = { AnyView(code($0)) }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: size * style.paragraphGap) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                switch block {
                case .paragraph(let runs):
                    prose(runs, italic: italic)
                case .heading(let runs, _):
                    Text(Self.attributed(runs, size: size + 2, design: design, bold: style.bold).highlighting(highlight))
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.text)
                        .padding(.top, 6)
                case .list(let items):
                    BulletList(items: items, spacing: size * style.itemGap,
                               bulletFont: style.sizedBullet ? .system(size: size, design: design) : nil) {
                        prose($0, italic: false)
                    }
                case .orderedList(let items):
                    NumberedList(items: items, spacing: size * style.itemGap, size: size, design: design) {
                        prose($0, italic: false)
                    }
                case .code(let text):
                    code(text)
                }
            }
        }
        .textSelection(.enabled)
    }

    private func prose(_ runs: [RichInline], italic: Bool) -> some View {
        ProseText(text: Self.attributed(runs, size: size, design: design, italic: italic, bold: style.bold),
                  color: color, lineSpacing: size * style.leading)
    }

    public static func attributed(
        _ runs: [RichInline], size: CGFloat, design: Font.Design = .serif, italic allItalic: Bool = false, bold: Font.Weight
    ) -> AttributedString {
        var out = AttributedString()
        for run in runs {
            switch run {
            case .text(let s, let isBold, let isItalic):
                var a = AttributedString(s)
                var font = Font.system(size: size, design: design)
                if isBold { font = font.weight(bold) }
                if isItalic || allItalic { font = font.italic() }
                a.font = font
                out += scriptsInSystemFont(a, size: size, design: design, weight: isBold ? bold : .regular)
            case .code(let s):
                let display = s.count <= 18 ? s.replacingOccurrences(of: " ", with: "\u{00A0}") : s
                out += AttributedString(LineGlue.code(display), attributes: .codeSpan(size: size * 0.84))
            case .link(let s, let url):
                var a = AttributedString(s)
                a.font = allItalic ? .system(size: size, design: design).italic() : .system(size: size, design: design)
                a.link = URL(string: url)
                a.foregroundColor = Theme.link
                a.underlineStyle = .single
                out += scriptsInSystemFont(a, size: size, design: design)
            case .script(let script, let inner):
                // The plain text's markers go along, with no size or color: what is copied from the
                // screen and what VoiceOver reads is `e^(−kn/m)`, not `e−kn/m`.
                let marks = script.marks(around: RichText.plain(inner))
                var raised = attributed(inner, size: size * 0.7, design: design, italic: allItalic, bold: bold)
                raised.baselineOffset = script == .sup ? size * 0.28 : size * -0.1
                out += hidden(marks.open) + raised + hidden(marks.close)
            }
        }
        return out
    }

    /// The serif draws `¹⁸` and `⁺` uneven and with a gap after; the system font has them right.
    private static func scriptsInSystemFont(_ text: AttributedString, size: CGFloat, design: Font.Design, weight: Font.Weight = .regular) -> AttributedString {
        guard design == .serif else { return text }
        var out = text
        for i in text.characters.indices where RichScript.characters.contains(text.characters[i]) {
            out[i..<text.characters.index(after: i)].font = .system(size: size, weight: weight)
        }
        return out
    }

    private static func hidden(_ mark: String) -> AttributedString {
        var a = AttributedString(mark)
        a.font = .system(size: 0.01)
        a.foregroundColor = .clear
        return a
    }
}
