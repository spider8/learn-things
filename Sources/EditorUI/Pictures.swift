import LearnCore
import LearnUI
import PieceUI
import SwiftUI

/// The snapshot of a test step that looks at the screen: the lines, the cursor and the mode.
struct ScreenShot: Equatable {
    let lines: [String]
    let row: Int
    let col: Int
    let mode: String

    init?(_ value: JSONValue) {
        guard let lines = value["lines"]?.array?.compactMap(\.string), let cursor = value["cursor"],
              let row = cursor["row"]?.int, let col = cursor["col"]?.int else { return nil }
        self.lines = lines
        self.row = row
        self.col = col
        mode = value["mode"]?.string ?? "normal"
    }
}

/// The gap buffer from the inside: the characters and the gap between `gapStart` and `gapEnd`.
struct GapShot: Equatable {
    /// The array's characters, with nil in the gap.
    let cells: [String?]
    let gapStart: Int
    let gapEnd: Int

    init?(_ value: JSONValue) {
        guard let chars = value["chars"]?.array, let start = value["gapStart"]?.int, let end = value["gapEnd"]?.int else { return nil }
        cells = chars.enumerated().map { index, char in index >= start && index < end ? nil : (char.string ?? "?") }
        gapStart = start
        gapEnd = end
    }
}

/// The piece table from the inside: the two texts and the list of pieces.
struct PiecesShot: Equatable {
    struct Piece: Equatable {
        let added: Bool
        let start: Int
        let length: Int
        let text: String
    }

    let original: String
    let added: String
    let pieces: [Piece]

    init?(_ value: JSONValue) {
        guard let original = value["original"]?.string, let added = value["added"]?.string, let list = value["pieces"]?.array else { return nil }
        self.original = original
        self.added = added
        pieces = list.compactMap { piece in
            guard let source = piece["source"]?.string, let start = piece["start"]?.int, let length = piece["length"]?.int else { return nil }
            let text = source == "added" ? added : original
            let chars = Array(text)
            let from = min(max(start, 0), chars.count)
            let to = min(from + max(length, 0), chars.count)
            return Piece(added: source == "added", start: start, length: length, text: String(chars[from..<to]))
        }
    }
}

/// The learner's figure and the reference's when it differs: side by side when both fit, to leave
/// height for the step that failed, and one below the other otherwise.
struct StepComparison<Shot: Equatable, Picture: View>: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let mine: Shot
    let reference: Shot?
    @ViewBuilder let draw: (Shot) -> Picture

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 12) { shots }
            VStack(alignment: .leading, spacing: 12) { shots }
        }
        .padding(.horizontal, 16)
    }

    @ViewBuilder private var shots: some View {
        shot(lang.t("Yours", "A sua"), mine)
        if let reference, reference != mine {
            shot(lang.t("Reference", "Referência"), reference)
        }
    }

    private func shot(_ title: String, _ shot: Shot) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            caption(title)
            draw(shot)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(Theme.label(10, scale: scale))
            .tracking(Theme.columnTracking)
            .foregroundStyle(Theme.tertiary)
    }
}

/// A piece of editor screen: up to 8 lines around the cursor, with the cursor drawn.
struct ScreenPicture: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let shot: ScreenShot

    var body: some View {
        let first = max(0, min(shot.row - 3, shot.lines.count - 8))
        let shown = Array(shot.lines.enumerated()).dropFirst(first).prefix(8)
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(shown), id: \.offset) { row, line in
                lineView(line, cursor: row == shot.row ? shot.col : nil)
            }
            Text(shot.mode == "insert" ? lang.t("INSERT", "INSERÇÃO") : shot.mode == "command" ? ":" : "NORMAL")
                .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.3, weight: .semibold, design: .monospaced))
                .foregroundStyle(Theme.secondary)
                .padding(.top, 6)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Line \(shot.row + 1), column \(shot.col + 1)", "Linha \(shot.row + 1), coluna \(shot.col + 1)"))
    }

    private func lineView(_ line: String, cursor: Int?) -> some View {
        let chars = Array(line)
        let width = max(chars.count, (cursor ?? -1) + 1)
        return HStack(spacing: 0) {
            ForEach(0..<max(width, 1), id: \.self) { i in
                let char = i < chars.count ? String(chars[i]) : " "
                let here = i == cursor
                Text(char == "\t" ? "→" : char)
                    .foregroundStyle(here && shot.mode != "insert" ? Color.white : char == "\t" ? Theme.tertiary : Theme.text)
                    .background {
                        if here {
                            if shot.mode == "insert" {
                                Rectangle().fill(CourseID.editor.color).frame(width: 2).frame(maxWidth: .infinity, alignment: .leading)
                            } else {
                                RoundedRectangle(cornerRadius: 2).fill(CourseID.editor.color)
                            }
                        }
                    }
            }
        }
        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.35, design: .monospaced))
        .frame(height: 18 * min(scale, 1.35), alignment: .leading)
    }
}

/// The gap buffer's array in cells, with the gap hatched.
struct GapPicture: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let shot: GapShot

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            FlowCells(count: shot.cells.count) { i in
                let cell = shot.cells[i]
                Text(cell.map { $0 == "\n" ? "↵" : $0 == " " ? "·" : $0 } ?? " ")
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, design: .monospaced))
                    .foregroundStyle(cell == nil ? Theme.tertiary : Theme.text)
                    .frame(width: 18 * min(scale, 1.35), height: 22 * min(scale, 1.35))
                    .background(cell == nil ? AnyShapeStyle(CourseID.editor.color.opacity(0.16)) : AnyShapeStyle(Theme.fill),
                                in: RoundedRectangle(cornerRadius: 3, style: .continuous))
            }
            Text(lang.t("gap: \(shot.gapStart) to \(shot.gapEnd) · \(shot.cells.count) cells",
                        "buraco: \(shot.gapStart) a \(shot.gapEnd) · \(shot.cells.count) células"))
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.35).monospacedDigit())
                .foregroundStyle(Theme.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Gap from \(shot.gapStart) to \(shot.gapEnd)", "Buraco de \(shot.gapStart) a \(shot.gapEnd)"))
    }
}

/// The pieces in order, each with the color of the text it comes from.
struct PiecesPicture: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let shot: PiecesShot

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            source(lang.t("original", "original"), shot.original, tint: TokenPalette.identifier)
            source(lang.t("added", "acrescentado"), shot.added, tint: TokenPalette.string)
            FlowLayout(spacing: 4) {
                ForEach(Array(shot.pieces.enumerated()), id: \.offset) { _, piece in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(visible(piece.text))
                            .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, design: .monospaced))
                            .foregroundStyle(Theme.text)
                        Text("\(piece.start)+\(piece.length)")
                            .font(Theme.scaled(10, scale: scale, maxFactor: 1.3).monospacedDigit())
                            .foregroundStyle(Theme.secondary)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .background((piece.added ? TokenPalette.string : TokenPalette.identifier).opacity(0.14),
                                in: RoundedRectangle(cornerRadius: 4, style: .continuous))
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("\(shot.pieces.count) pieces", "\(shot.pieces.count) pedaços"))
    }

    private func source(_ name: String, _ text: String, tint: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(name)
                .font(Theme.label(10, scale: scale))
                .tracking(Theme.columnTracking)
                .foregroundStyle(tint)
                .frame(width: 90 * min(scale, 1.3), alignment: .leading)
            Text(visible(text))
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, design: .monospaced))
                .foregroundStyle(Theme.text)
                .lineLimit(2)
        }
    }

    private func visible(_ text: String) -> String {
        text.isEmpty ? "∅" : text.replacingOccurrences(of: "\n", with: "↵")
    }
}

/// Cells of the same size that wrap when they don't fit.
private struct FlowCells<Cell: View>: View {
    let count: Int
    @ViewBuilder let cell: (Int) -> Cell

    var body: some View {
        FlowLayout(spacing: 3) {
            ForEach(0..<count, id: \.self) { cell($0) }
        }
    }
}

private struct FlowLayout: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var line: CGFloat = 0
        var widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                y += line + spacing
                x = 0
                line = 0
            }
            x += size.width + spacing
            line = max(line, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: widest, height: y + line)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var line: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                y += line + spacing
                x = bounds.minX
                line = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            line = max(line, size.height)
        }
    }
}
