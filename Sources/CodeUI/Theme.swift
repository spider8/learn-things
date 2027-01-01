import LearnCore
import LearnUI
import SwiftUI
import CodeCore

/// What the programming courses' theme has of its own; the common part is in LearnUI's `Theme`.
/// Each course's brand color is `CourseID`'s.
extension Theme {
    /// Tint of the primary buttons: the accent color chosen in System Settings.
    package static let accent = Color.accentColor
    package static let screenTitle = Font.title.bold()
    package static func screenTitle(_ scale: CGFloat) -> Font {
        Theme.scaled(22, scale: scale, maxFactor: 1.4, weight: .bold)
    }
}

extension TokenPalette {
    /// `println!` and friends in Rust; `nil`, `true`, and `iota` in Go; `$nome` and `${...}` in
    /// shell. Separated in hue and lightness from `number` (#945200) for color-blind reading.
    package static let macro = Color.adaptive(dark: 0xFF9F6B, light: 0xA33A12)
    /// Separated from `op` (#B02767) to tell lifetimes apart from operators.
    package static let lifetime = Color.adaptive(dark: 0xE39BFF, light: 0x8F2D8C)
    package static let attribute = Color.adaptive(dark: 0xA9B2C4, light: 0x52607A)
    /// `len` and `append` in Go; `echo`, `read`, and `local` in bash.
    package static let builtin = Color.adaptive(dark: 0x5DC9E2, light: 0x00758F)
}

/// Title and subtitle of the work screens, with an optional control on the right.
struct ScreenHeader<Trailing: View>: View {
    @Environment(\.textScale) private var scale
    let title: String
    let subtitle: String
    /// Below this width the title and the controls don't fit side by side.
    var stacksBelow: CGFloat = 0
    @ViewBuilder var trailing: Trailing

    @State private var width = CGFloat.infinity

    // The choice comes from the measured width, not from a ViewThatFits: on a screen that doesn't
    // scroll it measures the minimum height with one variant and draws the other, and the screen
    // goes past the window's size.
    var body: some View {
        let stacked = width < stacksBelow
        Group {
            if stacked {
                VStack(alignment: .trailing, spacing: 8) {
                    titles(lines: 2).frame(maxWidth: .infinity, alignment: .leading)
                    trailing.environment(\.headerIsStacked, true)
                }
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    titles(lines: 3)
                    Spacer(minLength: 0)
                    trailing
                }
            }
        }
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private func titles(lines: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(Theme.screenTitle(scale)).accessibilityAddTraits(.isHeader).foregroundStyle(Theme.text).lineLimit(1)
            Text(subtitle)
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.secondary)
                .lineLimit(lines)
                .help(subtitle)
        }
    }
}

extension EnvironmentValues {
    /// The open course's language: builds the chapter examples and colors the code.
    @Entry package var codeLanguage: (any CodeLanguage)?

    /// The header controls are under the title, in a narrow column, and become small so that the
    /// screen fits in the window's minimum height.
    @Entry var headerIsStacked = false
}

/// A file's name among uppercase labels: in their font, but with the letters as they are on disk,
/// because `JPG` and `jpg` are different names.
struct FileName: View {
    @Environment(\.textScale) private var scale
    let name: String
    let color: Color

    init(_ name: String, color: Color = Theme.secondary) {
        self.name = name
        self.color = color
    }

    var body: some View {
        Text(name)
            .font(Theme.label(10.5, scale: scale))
            .foregroundStyle(color)
    }
}

/// A result and the buttons for what to do with it: beside while the text has a good reading width,
/// below when not. The buttons never shrink.
struct ResultRow<Content: View, Actions: View>: View {
    @Environment(\.textScale) private var scale
    /// The width, at scale 1, that the text needs beside the buttons.
    let textWidth: CGFloat
    @ViewBuilder let content: Content
    @ViewBuilder let actions: Actions

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                content.frame(idealWidth: textWidth * min(scale, 1.45), maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 8) { actions }.fixedSize()
            }
            VStack(alignment: .leading, spacing: 8) {
                content.frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 8) { actions }.fixedSize()
            }
        }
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
                .font(.system(size: max(26 * min(scale, 1.35), 24)))
                .foregroundStyle(Theme.tertiary)
                .padding(.bottom, 6)
                .accessibilityHidden(true)
            Text(title)
                .font(Theme.scaled(13.5, scale: scale, maxFactor: 1.45, weight: .semibold))
                .foregroundStyle(Theme.text)
            Text(LocalizedStringKey(text))
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                .foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .frame(maxWidth: min(340 * min(scale, 1.3), 460))
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(24)
    }
}

/// Horizontal scrolling with the edge faded while there is more content that way.
struct OverflowHorizontalScroll<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView(.horizontal) { content }
            .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
            .horizontalScrollFade()
    }
}

/// The programming courses' Markdown: each code block becomes an example in the course's language,
/// and the `figure`, `memoria`, `cola`, `pastas`, and `alinhamento` blocks become drawings.
extension MarkdownText {
    package init(text: String, size: CGFloat = 14, color: Color = Theme.prose, design: Font.Design = .default, leading: CGFloat = 0.25) {
        self.init(text: text, size: size, color: color, design: design, leading: leading) { info, body, size in
            MarkdownExample(info: info, source: body, size: size)
        }
    }
}

/// A Markdown code block, as the language's engine decides it runs.
struct MarkdownExample: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.codeLanguage) private var codeLanguage
    @Environment(\.courseFigures) private var figures
    let info: String
    let source: String
    let size: CGFloat
    /// In a chapter, the width the block has even with little content; beyond it, it grows as far
    /// as the content needs. Without it, the block takes whatever width there is.
    var minimumWidth: CGFloat?

    var body: some View {
        if let id = CourseFigures.id(fence: info), let drawing = figures?.draw(id) {
            wide(FigureCard(drawing, caption: source, size: size))
        } else {
            block
        }
    }

    @ViewBuilder private var block: some View {
        let example = codeLanguage?.example(info: info, body: source)
            ?? .displayOnly(info: info, language: CodeExample.tags(info).first ?? "", body: source)
        switch example.language {
        case "memoria":
            drawing(example) { try MemoryDiagram($0, language: lang) } view: {
                MemoryDiagramView(diagram: $0, size: size, minimumWidth: minimumWidth)
            }
        case "cola":
            drawing(example) { try CheatSheet($0, language: lang) } view: { wide(CheatSheetView(sheet: $0, size: size)) }
        case "pastas":
            drawing(example) { try FolderTree($0, language: lang) } view: { wide(FolderTreeView(tree: $0, size: size)) }
        case "alinhamento":
            drawing(example) { try StructLayout.parse($0, language: lang) } view: { wide(StructLayoutView(structs: $0, size: size)) }
        default:
            // Other code, other output.
            wide(CodeBlock(example: example, size: size).id(example))
        }
    }

    @ViewBuilder private func wide(_ content: some View) -> some View {
        if let minimumWidth { content.wideBlock(minimum: minimumWidth) } else { content }
    }

    /// A drawing that can't be read falls back to code, with the error on top: the chapter test
    /// doesn't let that reach the app, but an author sees right away what went wrong.
    @ViewBuilder private func drawing<Drawing>(
        _ example: CodeExample, read: (String) throws -> Drawing, @ViewBuilder view: (Drawing) -> some View
    ) -> some View {
        switch Result(catching: { try read(example.display) }) {
        case .success(let drawing): view(drawing)
        case .failure(let error):
            VStack(alignment: .leading, spacing: 6) {
                Text(lang.t("Invalid \(example.language) block: ", "Bloco \(example.language) inválido: ") + String(describing: error))
                    .foregroundStyle(Theme.fail)
                CodeBlock(example: example, size: size)
            }
        }
    }
}

extension String {
    /// A rule's word as code. Some are phrases ("the second call to emphasize"), which stay as text.
    var ruleMarkdown: String { contains(/\s(a|de|em|com|of|in|with|to)\s/) ? self : "`\(self)`" }

    /// Only the snippets in backticks change: the size and color are the `Text`'s.
    var inlineMarkdown: AttributedString {
        guard var out = try? AttributedString(markdown: self, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)) else {
            return AttributedString(self)
        }
        MarkdownText.glueCode(&out, joinsCode: false)
        for run in out.runs where run.inlinePresentationIntent?.contains(.code) == true { out[run.range].backgroundColor = Theme.inlineCode }
        return out
    }
}
