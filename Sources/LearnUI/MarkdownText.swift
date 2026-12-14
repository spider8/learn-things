import SwiftUI

/// O Markdown dos enunciados e dicas (TCP e cursos de programação): parágrafos separados por
/// linha em branco, `## título`, listas com `- `, notas com `> `, `código` e **negrito**. O
/// bloco de código é de cada curso: o TCP mostra o texto numa caixa, os de programação montam
/// o exemplo com a linguagem do curso. Cada curso tem um `init` sem `code:` que o passa.
public struct MarkdownText: View {
    @Environment(\.textScale) private var scale
    private let blocks: [Block]
    private let baseSize: CGFloat
    private let color: Color
    private let design: Font.Design
    /// Entrelinha, em fração do corpo.
    private let leading: CGFloat
    private let code: (_ info: String, _ body: String, _ size: CGFloat) -> AnyView

    public init<Code: View>(
        text: String, size: CGFloat, color: Color, design: Font.Design, leading: CGFloat,
        @ViewBuilder code: @escaping (_ info: String, _ body: String, _ size: CGFloat) -> Code
    ) {
        blocks = Self.blocks(text)
        baseSize = size
        self.color = color
        self.design = design
        self.leading = leading
        self.code = { AnyView(code($0, $1, $2)) }
    }

    public enum Block: Hashable {
        case paragraph(String)
        case heading(String)
        case list([String])
        /// Um bloco de código, como veio, com o que segue as crases de abertura.
        case code(info: String, body: String)
        /// Uma nota destacada, escrita com `> ` no começo das linhas.
        case note(String)
    }

    private var size: CGFloat { baseSize * scale }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { i, block in
                view(block).padding(.top, gap(before: i))
            }
        }
        .textSelection(.enabled)
    }

    /// O espaço acima de cada bloco. O título fica mais perto do texto que ele abre do que do
    /// que veio antes, e o vão entre parágrafos é a entrelinha mais meia linha: com menos que
    /// isso, um parágrafo novo se confunde com uma linha nova.
    private func gap(before index: Int) -> CGFloat {
        guard index > 0 else { return 0 }
        if case .heading = blocks[index] { return size * 1.9 }
        if case .heading = blocks[index - 1] { return size * 0.55 }
        return size * (leading + 0.7)
    }

    @ViewBuilder private func view(_ block: Block) -> some View {
        switch block {
        case .paragraph(let text):
            prose(text)
        case .heading(let text):
            Text(text)
                .font(.system(size: size * 1.2, weight: .bold))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .id(text)
        case .list(let items):
            BulletList(items: items, spacing: size * (leading + 0.2), bulletFont: .system(size: size, design: design)) {
                prose($0)
            }
        case .code(let info, let body):
            code(info, body, size)
        case .note(let text):
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: "lightbulb")
                    .font(.system(size: size * 0.85))
                    .foregroundStyle(Theme.warn)
                    .accessibilityHidden(true)
                prose(text)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(radius: Theme.innerRadius, fill: Theme.warn.opacity(0.07))
        }
    }

    private func prose(_ text: String) -> some View {
        ProseText(text: Self.attributed(text, size: size, design: design), color: color, lineSpacing: size * leading)
    }

    /// Divide o texto em blocos: linhas em branco separam parágrafos, e dentro de um bloco de
    /// código nada é interpretado.
    public static func blocks(_ text: String) -> [Block] {
        var blocks: [Block] = []
        var paragraph: [String] = []
        var items: [String] = []
        var note: [String] = []
        var code: (info: String, lines: [String])?

        func flush() {
            if !paragraph.isEmpty { blocks.append(.paragraph(paragraph.joined(separator: " "))) }
            if !items.isEmpty { blocks.append(.list(items)) }
            if !note.isEmpty { blocks.append(.note(note.joined(separator: " "))) }
            paragraph = []
            items = []
            note = []
        }

        for line in text.components(separatedBy: "\n") {
            if let open = code {
                if line.trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                    blocks.append(.code(info: open.info, body: open.lines.joined(separator: "\n")))
                    code = nil
                } else {
                    code = (open.info, open.lines + [line])
                }
                continue
            }
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("```") {
                flush()
                code = (String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces), [])
            } else if trimmed.isEmpty {
                flush()
            } else if trimmed.hasPrefix("## ") {
                flush()
                blocks.append(.heading(String(trimmed.dropFirst(3))))
            } else if trimmed.hasPrefix(">") {
                if !paragraph.isEmpty || !items.isEmpty { flush() }
                note.append(trimmed.dropFirst().trimmingCharacters(in: .whitespaces))
            } else if trimmed.hasPrefix("- ") {
                if !paragraph.isEmpty || !note.isEmpty { flush() }
                items.append(String(trimmed.dropFirst(2)))
            } else if !items.isEmpty, line.hasPrefix("  ") {
                items[items.count - 1] += " " + trimmed
            } else {
                if !items.isEmpty || !note.isEmpty { flush() }
                paragraph.append(trimmed)
            }
        }
        if let code { blocks.append(.code(info: code.info, body: code.lines.joined(separator: "\n"))) }
        flush()
        return blocks
    }

    public static func attributed(_ markdown: String, size: CGFloat, design: Font.Design = .default) -> AttributedString {
        var out = (try? AttributedString(markdown: markdown, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(markdown)
        out.font = .system(size: size, design: design)
        for run in out.runs {
            guard let intent = run.inlinePresentationIntent else { continue }
            if intent.contains(.code) {
                // O monoespaçado parece maior que a serifada no mesmo corpo.
                out[run.range].mergeAttributes(.codeSpan(size: size * (design == .serif ? 0.84 : 0.9)))
            } else if intent.contains(.stronglyEmphasized) {
                out[run.range].font = .system(size: size, weight: .semibold, design: design)
                out[run.range].foregroundColor = Theme.text
            } else if intent.contains(.emphasized) {
                out[run.range].font = .system(size: size, design: design).italic()
            }
        }
        return out
    }
}
