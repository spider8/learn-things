import LearnCore
import LearnUI
import SwiftUI

/// Words made of characters that move: when a word splits, each letter goes with its part. What was
/// protected by quotes has a green background.
struct WordBoard: View {
    @Environment(\.textScale) private var scale
    @Environment(\.appLanguage) private var lang
    let words: [ExpansionSketch.Word]
    /// The other phases, so the height doesn't change from one to another.
    var reserving: [[ExpansionSketch.Word]]
    let width: CGFloat
    var size: CGFloat
    /// The number of the first word; nil means no numbering.
    var first: Int?
    /// The green background of what the quotes protect.
    var shield: Bool

    init(_ words: [ExpansionSketch.Word], reserving: [[ExpansionSketch.Word]] = [], width: CGFloat, size: CGFloat = 12.5, first: Int? = nil, shield: Bool = true) {
        self.words = words
        self.reserving = reserving
        self.width = width
        self.size = size
        self.first = first
        self.shield = shield
    }

    private var font: CGFloat { max(size * scale.figureScale, Theme.minimumSize) }
    private var cell: CGFloat { font * 0.63 }
    private var tall: CGFloat { font * 1.75 }
    private var label: CGFloat { 15 * scale.figureScale }

    var body: some View {
        let places = places(words)
        PinBoard(width, (reserving + [words]).map { self.places($0).height }.max() ?? 0) {
            ForEach(Array(words.enumerated()), id: \.element.id) { index, word in
                Color.clear
                    .inkBox(word.origin == .file ? ShellInk.glob : ShellInk.argument, dashed: word.marks.allSatisfy(\.isQuote))
                    .transition(.opacity)
                    .pin(places.boxes[index])
                if word.marks.isEmpty {
                    SmallText(lang.t("empty", "vazio"), color: ShellInk.argument)
                        .transition(.opacity)
                        .pin(places.boxes[index].midX, places.boxes[index].midY, .center)
                }
                if let first {
                    SmallText("\(first + index)")
                        .transition(.opacity)
                        .pin(places.boxes[index].midX, places.boxes[index].minY - 1, .bottom)
                }
            }
            ForEach(Array(zip(words.flatMap(\.marks), places.marks)), id: \.0.id) { mark, point in
                letter(mark).transition(.opacity).pin(point.x, point.y)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(words.map { $0.text.isEmpty ? lang.t("empty", "vazio") : $0.text }.joined(separator: "; "))
    }

    private func letter(_ mark: ExpansionSketch.Mark) -> some View {
        let color = mark.isQuote ? TokenPalette.op : mark.char == " " ? Theme.tertiary : mark.origin == .value ? ShellInk.value : Theme.text
        return Text(verbatim: visibleGlyph(mark.char))
            .font(.system(size: font, weight: mark.isQuote ? .bold : .medium, design: .monospaced))
            .foregroundStyle(color)
            .fixedSize()
            .frame(width: cell, height: tall)
            .background(ShellInk.quoted.opacity(shield && (mark.protected || mark.double) && mark.origin != .file ? 0.28 : 0))
    }

    private func places(_ words: [ExpansionSketch.Word]) -> (boxes: [CGRect], marks: [CGPoint], height: CGFloat) {
        let pad: CGFloat = 6, gap: CGFloat = 6, top = first == nil && reserving.isEmpty ? 0 : label, row = tall + 4 + top + 5
        var rows: [[CGFloat]] = [], used: CGFloat = 0
        for word in words {
            let wide = min(max(cell * CGFloat(word.marks.count) + pad * 2, word.marks.isEmpty ? 46 * scale.figureScale : 22 * scale.figureScale), width)
            if rows.isEmpty || used + gap + wide > width {
                rows.append([wide])
                used = wide
            } else {
                rows[rows.count - 1].append(wide)
                used += gap + wide
            }
        }
        var boxes: [CGRect] = [], marks: [CGPoint] = [], index = 0
        for (line, widths) in rows.enumerated() {
            var x = (width - widths.reduce(0, +) - gap * CGFloat(widths.count - 1)) / 2
            for wide in widths {
                let y = top + row * CGFloat(line), count = CGFloat(words[index].marks.count)
                boxes.append(CGRect(x: x, y: y, width: wide, height: tall + 4))
                for letter in words[index].marks.indices { marks.append(CGPoint(x: x + (wide - cell * count) / 2 + cell * CGFloat(letter), y: y + 2)) }
                x += wide + gap
                index += 1
            }
        }
        return (boxes, marks, row * CGFloat(max(rows.count, 1)) - 5)
    }
}
