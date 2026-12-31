import AppKit
import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// A list of guide blocks (text, tables, figures, examples…), in the order they come.
struct BlockList: View {
    let blocks: [GuideBlock]
    let chapter: Chapter
    var textSize: CGFloat = Theme.readingSize

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                BlockView(block: block, chapter: chapter, textSize: textSize)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A guide block. In the chapter each block is a row of the lazy stack; `BlockList` stacks the
/// nested blocks (callouts, exercise explanations).
struct BlockView: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let block: GuideBlock
    let chapter: Chapter
    var textSize: CGFloat = Theme.readingSize
    /// The figure's position in the chapter, for the "Figura 3" label.
    var figureNumber: Int?

    var body: some View {
        switch block {
        case .prose(let html):
            GuideText(blocks: BlockCache.rich(html), size: textSize)
        case .heading(let level, let text, _):
            Text(text)
                .font(level <= 3 ? Theme.scaled(18, scale: scale, weight: .bold) : Theme.subheading(scale))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, level <= 3 ? 12 : 6)
                .padding(.bottom, -6)
                .accessibilityAddTraits(.isHeader)
        case .quote(let html):
            HStack(alignment: .top, spacing: 14) {
                Capsule().fill(Theme.tertiary).frame(width: 3)
                GuideText(blocks: BlockCache.rich(html), size: textSize - 1, color: Theme.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, 4)
        case .definitions(let items):
            DefinitionList(items: items, textSize: textSize)
        case .code(let lang, let caption, let text):
            VStack(alignment: .leading, spacing: 6) {
                let title = caption ?? lang
                if !title.isEmpty { LabelText(title) }
                CodeBlock(code: text, language: Self.highlighting(lang), size: 13)
            }
        case .table(let table):
            GuideTableView(table: table)
        case .figure(let svg, let label, let caption):
            FigureView(svg: svg, number: figureNumber, title: label, caption: caption)
        case .drawing(let id, let title, let caption):
            GuideDrawingView(id: id, number: figureNumber, title: title, caption: caption)
        case .callout(let kind, let label, let title, let blocks):
            CalloutView(kind: kind, label: label, title: title, blocks: blocks, chapter: chapter)
        case .example(let example):
            ExampleCard(example: example, chapter: chapter)
        case .exercise(let exercise):
            GuideExerciseCard(exercise: exercise, chapter: chapter)
        case .quiz(let quiz):
            QuizCard(quiz: quiz).asksNoWidth()
        case .lab(let id, let title):
            LabPlayerView(id: id, title: title, recording: app.labs[id])
        }
    }

    private static let sqlDialects: Set<String> = [
        "sql", "psql", "plpgsql", "postgresql", "mysql", "sqlite", "oracle", "duckdb", "clickhouse", "cockroachdb",
    ]

    /// "sql (standard)", "postgresql (production)", "mysql 8": the first term says whether the
    /// snippet is SQL. "postgresql.conf" and "pg_hba.conf" aren't.
    private static func highlighting(_ lang: String) -> String {
        let head = lang.lowercased().split { $0 == " " || $0 == "(" }.first.map(String.init) ?? ""
        return sqlDialects.contains(head) ? "sql" : "text"
    }
}

extension GuideBlock {
    /// Blocks that leave the reading column and take up the page width.
    var isWide: Bool {
        switch self {
        case .code, .table, .figure, .drawing, .example, .exercise, .quiz, .lab: true
        case .prose, .heading, .quote, .definitions, .callout: false
        }
    }
}

/// Already parsed HTML, so the chapter doesn't parse again on each redraw.
@MainActor
enum BlockCache {
    private static var rich: [String: [RichBlock]] = [:]

    static func rich(_ html: String) -> [RichBlock] {
        if let hit = rich[html] { return hit }
        let blocks = RichText.parse(html)
        rich[html] = blocks
        return blocks
    }

    static func clear() {
        rich.removeAll()
    }
}

private struct DefinitionList: View {
    @Environment(\.textScale) private var scale
    @Environment(\.searchHighlight) private var highlight
    let items: [GuideDefinition]
    let textSize: CGFloat

    var body: some View {
        let size = max((textSize - 1) * scale, Theme.minimumSize)
        // `cost=startup..total` doesn't wrap and goes a little past 150.
        let width = max(150 * scale, items.map { RichText.longestWord(BlockCache.rich($0.term), size: size) }.max() ?? 0)
        Grid(alignment: .topLeading, horizontalSpacing: 20, verticalSpacing: 12) {
            ForEach(Array(items.enumerated()), id: \.offset) { i, item in
                if i > 0 { Divider().overlay(Theme.hairline) }
                GridRow {
                    Text(GuideText.line(item.term, size: size, bold: true).highlighting(highlight))
                        .foregroundStyle(Theme.text)
                        .frame(width: width, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                    GuideText(blocks: BlockCache.rich(item.html), size: textSize - 1)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Guide table. Cell text wraps at words, and the table only scrolls sideways when not even the
/// longest word of each column fits.
struct GuideTableView: View {
    @Environment(\.textScale) private var scale
    @Environment(\.appLanguage) private var lang
    let table: GuideTable
    @State private var fit = Fit.roomy

    private enum Fit { case roomy, tight, scrolls }

    /// Empty header in the first column: it carries the name of each row.
    private var rowHeaders: Bool { table.head.first?.isEmpty == true }

    var body: some View {
        let words = columnWords.reduce(0, +)
        let columns = CGFloat(table.head.count)
        // A table with many columns tightens the padding before hiding the last one.
        let inset: CGFloat = fit == .roomy ? 10 : 5
        Card(padding: 6) {
            VStack(alignment: .leading, spacing: 0) {
                FlexTable(
                    header: table.head.map(header),
                    rows: table.rows.map { row in
                        row.enumerated().map { column, html in
                            column == 0 && rowHeaders ? rowHeader(html) : cell(html)
                        }
                    },
                    maxColumn: 440 * scale,
                    insets: EdgeInsets(top: 9, leading: inset, bottom: 9, trailing: inset)
                )
                .onGeometryChange(for: Fit.self) { geometry in
                    let width = geometry.size.width
                    if width == 0 || words + columns * 20 <= width { return .roomy }
                    return words + columns * 10 <= width + 1 ? .tight : .scrolls
                } action: { fit = $0 }
                if fit == .scrolls {
                    ScrollSidewaysNote(text: lang.t("There are more columns to the right: scroll the table sideways.",
                                                    "Há mais colunas à direita: role a tabela para o lado."))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .asksNoWidth()
                }
            }
        }
    }

    /// The longest word of each column, below which `FlexTable` scrolls.
    private var columnWords: [CGFloat] {
        table.head.indices.map { column in
            table.rows.reduce(headerWord(table.head[column])) { widest, row in
                guard column < row.count else { return widest }
                return max(widest, column == 0 && rowHeaders ? rowHeaderWord(row[column]) : cellWord(row[column]))
            }
        }
    }

    private func headerWord(_ html: String) -> CGFloat {
        let text = RichText.plain(html).uppercased()
        let font = NSFont.monospacedSystemFont(ofSize: max(10 * min(scale, 1.4), Theme.minimumSize), weight: .semibold)
        let longest = text.split(separator: " ").map(\.count).max() ?? 0
        return FlexColumns.longestWord(text, font: font) + CGFloat(longest) * Theme.columnTracking
    }

    private func rowHeaderWord(_ html: String) -> CGFloat {
        let font = NSFont.systemFont(ofSize: max(13 * min(scale, 1.6), Theme.minimumSize), weight: .semibold)
        return FlexColumns.longestWord(RichText.plain(html), font: font)
    }

    private func cellWord(_ html: String) -> CGFloat {
        RichText.longestWord(BlockCache.rich(html), size: max(13 * scale, Theme.minimumSize))
    }

    private func header(_ html: String) -> FlexCell {
        FlexCell(minWidth: headerWord(html)) {
            Text(RichText.plain(html).uppercased())
                .font(Theme.label(10, scale: scale))
                .tracking(Theme.columnTracking)
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func rowHeader(_ html: String) -> FlexCell {
        FlexCell(minWidth: rowHeaderWord(html)) {
            Text(RichText.plain(html))
                .font(Theme.scaled(13, scale: scale, weight: .semibold))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func cell(_ html: String) -> FlexCell {
        FlexCell(minWidth: cellWord(html)) {
            GuideText(blocks: BlockCache.rich(html), size: 13)
        }
    }
}

private extension RichText {
    /// The longest word in the text, in points. A word can join runs: `pg_tables` in code and the
    /// comma after it wrap together.
    static func longestWord(_ blocks: [RichBlock], size: CGFloat) -> CGFloat {
        func serif(_ weight: NSFont.Weight) -> NSFont {
            let system = NSFont.systemFont(ofSize: size, weight: weight)
            return system.fontDescriptor.withDesign(.serif).flatMap { NSFont(descriptor: $0, size: size) } ?? system
        }
        let regular = serif(.regular), bold = serif(.semibold)
        let small = NSFont.systemFont(ofSize: size * 0.7) // superscript or subscript
        // The one for `.codeSpan`, code in the middle of text.
        let mono = NSFont.monospacedSystemFont(ofSize: size * 0.84, weight: .regular)
        var longest: CGFloat = 0

        func measure(_ runs: [RichInline], inset: CGFloat = 0) {
            var word: CGFloat = 0
            for run in runs {
                let (text, font): (String, NSFont) = switch run {
                case .text(let s, let isBold, _): (s, isBold ? bold : regular)
                // As in `RichTextView`: a short code span doesn't wrap at spaces.
                case .code(let s): (s.count <= 18 ? s.replacingOccurrences(of: " ", with: "_") : s, mono)
                case .link(let s, _): (s, regular)
                case .script(_, let inner): (RichText.plain(inner), small)
                }
                for (i, part) in text.split(omittingEmptySubsequences: false, whereSeparator: \.isWhitespace).enumerated() {
                    if i > 0 { word = 0 }
                    word += (String(part) as NSString).size(withAttributes: [.font: font]).width
                    longest = max(longest, word + inset)
                }
            }
        }

        for block in blocks {
            switch block {
            case .paragraph(let runs), .heading(let runs, _): measure(runs)
            case .list(let items): items.forEach { measure($0, inset: size) }
            case .orderedList(let items): items.forEach { measure($0, inset: size * 1.35 + 8) }
            case .code: break
            }
        }
        return longest.rounded(.up) + 1
    }
}

/// The "Pitfall", "Deep dive", "In PostgreSQL" and "Note" boxes.
private struct CalloutView: View {
    @Environment(\.textScale) private var scale
    let kind: String
    let label: String
    let title: String
    let blocks: [GuideBlock]
    let chapter: Chapter

    var body: some View {
        let (symbol, color) = style
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                Image(systemName: symbol)
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold))
                    .foregroundStyle(color)
                    .accessibilityHidden(true)
                LabelText(label, color: color)
            }
            if !title.isEmpty {
                HighlightedText(title)
                    .font(Theme.subheading(scale))
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            BlockList(blocks: blocks, chapter: chapter, textSize: 15)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(color.opacity(0.07), in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous).strokeBorder(color.opacity(0.22)))
    }

    private var style: (String, Color) {
        switch kind {
        case "warn": ("exclamationmark.triangle.fill", Theme.warn)
        case "deep": ("arrow.down.to.line", Catalog.internals)
        case "pg": ("cylinder.split.1x2", Catalog.lab)
        case "tip": ("lightbulb", Theme.pass)
        default: ("info.circle", Theme.secondary)
        }
    }
}
