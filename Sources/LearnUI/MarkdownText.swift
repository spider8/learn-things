import SwiftUI

/// The Markdown of statements and hints (TCP and the programming courses): paragraphs separated by
/// a blank line, `## título`, lists with `- `, notes with `> `, `código` and **negrito**. The code
/// block belongs to each course: TCP shows the text in a box, the programming ones build the
/// example with the course's language. Each course has an `init` without `code:` that passes it.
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
    /// Line spacing, as a fraction of the font size.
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
        /// A code block, as it came, with what follows the opening backticks.
        case code(info: String, body: String)
        /// A highlighted note, written with `> ` at the start of the lines.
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

    /// The space above each block. A heading sits closer to the text it opens than to what came
    /// before, and the gap between paragraphs is the line spacing plus half a line: with less than
    /// that, a new paragraph looks like a new line.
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
                // Selectable text drops the heading trait, unless it's an element of its own.
                .accessibilityElement(children: .combine)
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

    /// The cell's longest word in the widest font it may come out in: the code's monospace, or the
    /// text's bold, in which an all-caps acronym ("RECOVER") is wider than monospace.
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

    /// Splits the text into blocks: blank lines separate paragraphs, and nothing is interpreted
    /// inside a code block.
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
        glueCode(&out, joinsCode: false)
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

    /// `código` with non-breaking spaces, when it is short and the break would fall next to an
    /// operator or a comma: `a / 24` split over two lines can't be read. Between words (`go run
    /// main.go`) a break does no harm.
    nonisolated static func joined(_ code: String) -> String {
        let parts = code.split(separator: " ")
        guard code.count <= 18, parts.count > 1,
              parts.contains(where: { $0.hasSuffix(",") || !$0.contains { $0.isLetter || $0.isNumber } }) else { return code }
        return code.replacingOccurrences(of: " ", with: "\u{00A0}")
    }

    /// The text's `código`, with what is short kept whole on one line. It applies to every course,
    /// including Shell, which turns `joinsCode` off.
    public nonisolated static func glueCode(_ text: inout AttributedString, joinsCode: Bool = true) {
        // Back to front: replacing the text shifts what comes after.
        for run in text.runs.reversed() where run.inlinePresentationIntent?.contains(.code) == true {
            let code = String(text[run.range].characters), glued = LineGlue.code(joinsCode ? joined(code) : code)
            if glued != code { text.replaceSubrange(run.range, with: AttributedString(glued, attributes: run.attributes)) }
        }
    }

    /// Text the learner typed, as code: a backtick in it calls for a two-backtick fence.
    public nonisolated static func code(_ text: String) -> String {
        text.contains("`") ? "`` \(text) ``" : "`\(text)`"
    }

    /// The text as it reads on screen, without backticks or asterisks: for the screen reader and tooltips.
    public nonisolated static func plain(_ markdown: String) -> String {
        (try? AttributedString(markdown: markdown, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            .map { String($0.characters) } ?? markdown
    }

    /// A prefix such as /24 doesn't split after the slash. Inside `código` nothing changes: it is
    /// copied as is.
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
        glueCode(&out, joinsCode: joinsCode)
        glueSlashes(&out)
        for run in out.runs {
            guard let intent = run.inlinePresentationIntent else { continue }
            if intent.contains(.code) {
                // Monospace looks bigger than the serif at the same size.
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
