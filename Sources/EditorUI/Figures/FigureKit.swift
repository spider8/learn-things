import EditorCore
import LearnCore
import LearnUI
import PieceUI
import SwiftUI

// The drawing pieces the chapter figures share. A color means the same thing in all of them: the
// count, the verb, the noun, the original text and the added one.

enum FigureInk {
    static let count = TokenPalette.number
    static let verb = CourseID.editor.accessibleColor
    static let motion = TokenPalette.identifier
    static let object = TokenPalette.type
    static let action = TokenPalette.keyword
    static let original = TokenPalette.identifier
    static let added = TokenPalette.string
}

/// The keys of a command, one per keycap, with `<Esc>` whole.
struct Keycaps: View {
    let keys: String
    var tint: Color? = FigureInk.verb
    var size: CGFloat = 13

    static func split(_ keys: String) -> [String] {
        keys.matches(of: /<[\w-]+>|./).map { String($0.output) }
    }

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(Self.split(keys).enumerated()), id: \.offset) { _, key in
                Keycap(key: key, tint: tint, size: size)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(keys)
    }
}

/// A miniature editor: the lines, the cursor in the mode's shape, and a marked range.
struct EditorSnippet: View {
    @Environment(\.textScale) private var scale
    let lines: [String]
    var cursor: TextPos?
    var inserting = false
    var marked: TextSpan?
    var markTint = FigureInk.verb
    /// How many lines the box reserves, so before and after have the same height.
    var rows = 0

    var body: some View {
        let s = scale.figureScale
        VStack(alignment: .leading, spacing: 2) {
            ForEach(0..<max(lines.count, rows), id: \.self) { row in
                line(row, s: s)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lines.map(visibleText).joined(separator: ", "))
    }

    private func line(_ row: Int, s: CGFloat) -> some View {
        let chars = row < lines.count ? Array(lines[row]) : []
        let whole = row < lines.count && marked?.isLines == true && marked?.contains(row: row, col: 0) == true
        let caret = cursor?.row == row ? cursor?.col : nil
        return HStack(spacing: 0) {
            ForEach(0..<max(chars.count, (caret ?? -1) + 1, 1), id: \.self) { col in
                let here = col == caret
                let taken = !whole && col < chars.count && marked?.contains(row: row, col: col) == true
                Text(col < chars.count ? String(chars[col]) : " ")
                    .foregroundStyle(here && !inserting ? Color.white : Theme.text)
                    // Whole width: at a fraction of a point, the marked range shows the seams.
                    .frame(width: (8.8 * s).rounded(), height: 20 * s)
                    .background {
                        if here, !inserting {
                            RoundedRectangle(cornerRadius: 2).fill(CourseID.editor.color)
                        }
                    }
                    .background(taken ? markTint.opacity(0.28) : .clear)
                    .overlay(alignment: .leading) {
                        if here, inserting { Rectangle().fill(FigureInk.verb).frame(width: 2) }
                    }
            }
            Spacer(minLength: 0)
        }
        .font(Theme.scaled(13.5, scale: scale, maxFactor: 1.4, design: .monospaced))
        .background(whole ? markTint.opacity(0.28) : .clear, in: RoundedRectangle(cornerRadius: 2))
    }
}

/// The before and after of a command, with an arrow between the two.
struct BeforeAfter: View {
    let example: EditExample
    var marksTaken = true
    /// Only the first lines, when the others don't change.
    var lines = Int.max

    var body: some View {
        let rows = min(max(example.before.count, example.after.count), lines)
        HStack(spacing: 8) {
            EditorSnippet(lines: Array(example.before.prefix(lines)), cursor: example.cursor, marked: marksTaken ? example.taken : nil, rows: rows)
            FigureArrow()
            EditorSnippet(lines: Array(example.after.prefix(lines)), cursor: example.landing, inserting: example.inserting,
                          marked: example.added, markTint: FigureInk.added, rows: rows)
        }
    }
}

/// The register's content, with what it remembers besides the text.
struct RegisterChip: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let text: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "doc.on.clipboard")
                .foregroundStyle(FigureInk.added)
                .accessibilityLabel(lang.t("Register", "Registrador"))
            Text(visibleText(text))
                .foregroundStyle(Theme.text)
                .lineLimit(2)
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(FigureInk.added.opacity(0.12), in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
    }
}
