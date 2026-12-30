import SwiftUI

/// O Markdown dos enunciados e dicas (TCP e cursos de programação): parágrafos separados por
/// linha em branco, `## título`, listas com `- `, notas com `> `, `código` e **negrito**. O
/// bloco de código é de cada curso: o TCP mostra o texto numa caixa, os de programação montam
/// o exemplo com a linguagem do curso. Cada curso tem um `init` sem `code:` que o passa.
public struct MarkdownText: View {
    @Environment(\.textScale) private var scale
    @Environment(\.searchHighlight) private var highlight
    @Environment(\.sectionAnchors) private var sectionAnchors
    @Environment(\.readingPlace) private var readingPlace
    @Environment(\.joinsShortCode) private var joinsShortCode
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

    public enum Block: Hashable, Sendable {
        case paragraph(String)
        case heading(String)
        case list([String])
        case orderedList([String])
        case table(headers: [String], rows: [[String]])
        /// Um bloco de código, como veio, com o que segue as crases de abertura.
        case code(info: String, body: String)
        /// Uma nota destacada, escrita com `> ` no começo das linhas.
        case note(String)
    }

    private var size: CGFloat { baseSize * scale }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { i, block in
                view(block).modifier(SegmentRow(index: i)).padding(.top, gap(before: i))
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
        if case .heading = blocks[index - 1] { return size * 0.65 }
        return size * (leading + 0.7)
    }

    @ViewBuilder private func view(_ block: Block) -> some View {
        switch block {
        case .paragraph(let text):
            prose(text)
        case .heading(let text):
            Text(Self.attributedHeading(text, size: size * 1.2).highlighting(highlight))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .sectionBookmark(sectionAnchors[text.trimmingCharacters(in: .whitespaces)])
                .onGeometryChange(for: Bool.self) { $0.frame(in: .scrollView).minY < 80 } action: { readingPlace?.mark(text, passed: $0) }
                .id(text)
        case .list(let items):
            BulletList(items: items, spacing: size * (leading + 0.2), bulletFont: .system(size: size, design: design)) {
                prose($0)
            }
        case .orderedList(let items):
            NumberedList(items: items, spacing: size * (leading + 0.2), size: size, design: design) { prose($0) }
        case .table(let headers, let rows):
            FlexTable(
                header: headers.map { cell($0, header: true) },
                rows: rows.map { row in headers.indices.map { cell($0 < row.count ? row[$0] : "") } },
                maxColumn: 440 * scale
            ) { $0.isMultiple(of: 2) ? .clear : Theme.fill }
            .clipShape(.rect(cornerRadius: Theme.innerRadius, style: .continuous))
            .card(radius: Theme.innerRadius)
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

    private func cell(_ text: String, header: Bool = false) -> FlexCell {
        let size = max(size * 0.88, Theme.minimumSize)
        let attributed = Self.attributed(text, size: size, design: header ? .default : design, joinsCode: joinsShortCode)
        let text = String(attributed.characters)
        return FlexCell(minWidth: Self.cellMinimum(text, size: size, design: header ? .default : design, header: header)) {
            Text(attributed.highlighting(highlight))
                .fontWeight(header ? .semibold : nil)
                .foregroundStyle(header ? Theme.text : color)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// A maior palavra da célula na fonte mais larga em que ela pode sair: a monoespaçada do código,
    /// ou o negrito do texto, em que uma sigla em maiúsculas ("RECOVER") passa da monoespaçada.
    nonisolated static func cellMinimum(_ text: String, size: CGFloat, design: Font.Design, header: Bool) -> CGFloat {
        let code = NSFont.monospacedSystemFont(ofSize: size * 0.9, weight: header ? .semibold : .regular)
        let bold = NSFont.systemFont(ofSize: size, weight: .bold)
        let serif = design == .serif ? bold.fontDescriptor.withDesign(.serif).flatMap { NSFont(descriptor: $0, size: size) } : nil
        return max(FlexColumns.longestWord(text, font: code), FlexColumns.longestWord(text, font: serif ?? bold))
    }

    private func prose(_ text: String) -> some View {
        ProseText(text: Self.attributed(text, size: size, design: design, joinsCode: joinsShortCode), color: color, lineSpacing: size * leading)
    }

    private nonisolated static func orderedPrefix(_ line: String) -> String? {
        var idx = line.startIndex
        var digits = 0
        while idx < line.endIndex, line[idx].isNumber {
            idx = line.index(after: idx)
            digits += 1
        }
        guard digits > 0, idx < line.endIndex, line[idx] == "." else { return nil }
        let afterDot = line.index(after: idx)
        guard afterDot < line.endIndex, line[afterDot] == " " else { return nil }
        return String(line[line.index(after: afterDot)...])
    }

    private nonisolated static func isTableRow(_ line: String) -> Bool {
        line.hasPrefix("|") && line.filter({ $0 == "|" }).count >= 2
    }

    private nonisolated static func isTableSeparator(_ line: String) -> Bool {
        guard isTableRow(line) else { return false }
        let stripped = line.replacingOccurrences(of: "|", with: "")
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: ":", with: "")
            .trimmingCharacters(in: .whitespaces)
        return stripped.isEmpty && line.contains("-")
    }

    private nonisolated static func parseTableCells(_ line: String) -> [String] {
        var trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("|") { trimmed.removeFirst() }
        if trimmed.hasSuffix("|") { trimmed.removeLast() }
        return trimmed.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
    }

    /// Divide o texto em blocos: linhas em branco separam parágrafos, e dentro de um bloco de
    /// código nada é interpretado.
    public nonisolated static func blocks(_ text: String) -> [Block] {
        var blocks: [Block] = []
        var paragraph: [String] = []
        var items: [String] = []
        var ordered: [String] = []
        var tableLines: [String] = []
        var note: [String] = []
        var code: (info: String, lines: [String])?

        func flushTable() {
            guard !tableLines.isEmpty else { return }
            if tableLines.count >= 2, isTableSeparator(tableLines[1]) {
                let headers = parseTableCells(tableLines[0])
                let rows = tableLines.dropFirst(2).map(parseTableCells)
                blocks.append(.table(headers: headers, rows: rows))
            } else {
                blocks.append(.paragraph(tableLines.joined(separator: " ")))
            }
            tableLines = []
        }

        func flush() {
            if !paragraph.isEmpty { blocks.append(.paragraph(paragraph.joined(separator: " "))) }
            if !items.isEmpty { blocks.append(.list(items)) }
            if !ordered.isEmpty { blocks.append(.orderedList(ordered)) }
            flushTable()
            if !note.isEmpty { blocks.append(.note(note.joined(separator: " "))) }
            paragraph = []
            items = []
            ordered = []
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
            } else if isTableRow(trimmed) {
                if !paragraph.isEmpty || !items.isEmpty || !ordered.isEmpty || !note.isEmpty { flush() }
                tableLines.append(trimmed)
            } else if trimmed.hasPrefix(">") {
                if !paragraph.isEmpty || !items.isEmpty || !ordered.isEmpty || !tableLines.isEmpty { flush() }
                note.append(trimmed.dropFirst().trimmingCharacters(in: .whitespaces))
            } else if trimmed.hasPrefix("- ") {
                if !paragraph.isEmpty || !ordered.isEmpty || !note.isEmpty || !tableLines.isEmpty { flush() }
                items.append(String(trimmed.dropFirst(2)))
            } else if let item = orderedPrefix(trimmed) {
                if !paragraph.isEmpty || !items.isEmpty || !note.isEmpty || !tableLines.isEmpty { flush() }
                ordered.append(item)
            } else if !items.isEmpty, line.hasPrefix("  ") {
                items[items.count - 1] += " " + trimmed
            } else if !ordered.isEmpty, line.hasPrefix("  ") {
                ordered[ordered.count - 1] += " " + trimmed
            } else {
                if !items.isEmpty || !ordered.isEmpty || !note.isEmpty || !tableLines.isEmpty { flush() }
                paragraph.append(trimmed)
            }
        }
        if let code { blocks.append(.code(info: code.info, body: code.lines.joined(separator: "\n"))) }
        flush()
        return blocks
    }

    public static func attributedHeading(_ markdown: String, size: CGFloat) -> AttributedString {
        var out = (try? AttributedString(markdown: markdown, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(markdown)
        out.font = .system(size: size, weight: .bold)
        for run in out.runs {
            guard let intent = run.inlinePresentationIntent else { continue }
            if intent.contains(.code) {
                var span = AttributeContainer()
                span.font = .system(size: size * 0.88, weight: .semibold, design: .monospaced)
                span.backgroundColor = Theme.inlineCode
                span.foregroundColor = Theme.text
                out[run.range].mergeAttributes(span)
            }
        }
        return out
    }

    /// `código` com espaços que não quebram, quando ele é curto e a quebra cairia junto de um operador
    /// ou de uma vírgula: `a / 24` partido em duas linhas não se lê. Entre palavras a quebra não
    /// atrapalha, e um comando (`go run main.go`) se copia para o Terminal como está.
    ///
    nonisolated static func joined(_ code: String) -> String {
        let parts = code.split(separator: " ")
        guard code.count <= 18, parts.count > 1,
              parts.contains(where: { $0.hasSuffix(",") || !$0.contains { $0.isLetter || $0.isNumber } }) else { return code }
        return code.replacingOccurrences(of: " ", with: "\u{00A0}")
    }

    /// `${nome##*.}` não se parte entre o `$` e a chave, com um caractere que não aparece. O campo de código o
    /// tira ao colar (`EditorTextView.paste`); um código com espaço é um comando, e fica como está.
    ///
    /// Vale em todo curso, também no Shell, que desliga `joinsShortCode`: enquanto isto morava em `joined`, só o
    /// Shell, onde o `${` aparece, ficava sem.
    nonisolated static func glueDollar(_ code: String) -> String {
        code.contains(" ") ? code : code.replacing(#/\$(?=[{(])/#, with: "$\u{2060}")
    }

    /// Um texto que o aluno digitou, como código: a crase dele pede uma cerca de duas.
    public nonisolated static func code(_ text: String) -> String {
        text.contains("`") ? "`` \(text) ``" : "`\(text)`"
    }

    /// O texto como ele se lê na tela, sem crases nem asteriscos: para o leitor de tela e as dicas.
    public nonisolated static func plain(_ markdown: String) -> String {
        (try? AttributedString(markdown: markdown, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            .map { String($0.characters) } ?? markdown
    }

    /// Um prefixo como /24 não se parte depois da barra. Dentro de `código` nada muda: ele se copia como está.
    nonisolated static func glueSlashes(_ text: inout AttributedString) {
        for run in text.runs.reversed() where run.inlinePresentationIntent?.contains(.code) != true {
            let words = String(text[run.range].characters)
            guard words.contains("/") else { continue }
            let glued = words.replacing(#/(^|[\s(])/(\d)/#) { "\($0.1)/\u{2060}\($0.2)" }
            if glued != words { text.replaceSubrange(run.range, with: AttributedString(glued, attributes: run.attributes)) }
        }
    }

    public static func attributed(_ markdown: String, size: CGFloat, design: Font.Design = .default, joinsCode: Bool = true) -> AttributedString {
        var out = (try? AttributedString(markdown: markdown, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(markdown)
        out.font = .system(size: size, design: design)
        // De trás para a frente: trocar o texto desloca o que vem depois.
        for run in out.runs.reversed() where run.inlinePresentationIntent?.contains(.code) == true {
            let code = String(out[run.range].characters), glued = glueDollar(joinsCode ? joined(code) : code)
            if glued != code { out.replaceSubrange(run.range, with: AttributedString(glued, attributes: run.attributes)) }
        }
        glueSlashes(&out)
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
