import LearnCore
import LearnUI
import SwiftUI

/// Where a position falls in the text. The positions come from JavaScript and count in UTF-16.
enum InputPlace: Equatable {
    case character(Int)
    case end
    /// Before the start or after the end: only a faulty parser points there.
    case outside

    init(_ offset: Int, in text: String) {
        let units = text.utf16
        guard offset >= 0, offset <= units.count else { self = .outside; return }
        guard offset < units.count else { self = .end; return }
        // In the middle of a two-unit character, the character counts.
        var start = 0
        for (index, character) in text.enumerated() {
            start += character.utf16.count
            if offset < start { self = .character(index); return }
        }
        self = .end
    }
}

/// An input with the character where the parser stopped in one cell, and where it should stop in
/// another, with the legend below. The end of input also has a cell.
struct MarkedInput: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let input: String
    let stopped: Int?
    var expected: Int?
    /// The parser was really supposed to reject the input: the stop mark is no longer an error.
    var passed = false
    /// What to say about the stop instead of the position.
    var message: String?
    var size: CGFloat = 12

    var body: some View {
        VStack(alignment: .leading, spacing: 6 * scale) {
            Self.text(input, marks: marks, language: app.language)
                .font(.system(size: max(size * scale, Theme.minimumSize), design: .monospaced))
                .foregroundStyle(Theme.text)
                .lineSpacing(4 * scale)
                .textRenderer(MarkRenderer())
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(visibleInput(input, language: app.language))
            if message != nil || stopped != nil {
                caption(stoppedText, mark: passed ? .agreed : .stopped)
                    .accessibilityLabel([message, stopped.map(sentence)].compactMap { $0 }.joined(separator: ". "))
            }
            if let expected, expected != stopped {
                caption(app.t("Should stop ", "Devia parar ") + position(expected), mark: .expected)
            }
        }
    }

    private var marks: [(place: InputPlace, mark: InputMark)] {
        var marks: [(InputPlace, InputMark)] = []
        if let stopped { marks.append((InputPlace(stopped, in: input), passed ? .agreed : .stopped)) }
        if let expected, expected != stopped { marks.append((InputPlace(expected, in: input), .expected)) }
        return marks
    }

    private var stoppedText: String { message ?? stopped.map(sentence) ?? "" }

    private func sentence(_ offset: Int) -> String { app.t("Stopped ", "Parou ") + position(offset) }

    private func position(_ offset: Int) -> String {
        app.t("at position \(offset), ", "na posição \(offset), ") + Self.describe(InputPlace(offset, in: input), in: input, language: app.language)
    }

    private func caption(_ text: String, mark: InputMark) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: mark.symbol).foregroundStyle(mark.color).accessibilityHidden(true)
                .frame(width: max(size * scale, Theme.minimumSize) * 1.3)
            Text(text).foregroundStyle(Theme.prose).fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: max(size * scale, Theme.minimumSize)))
    }

    static func describe(_ place: InputPlace, in input: String, language: AppLanguage) -> String {
        switch place {
        case .outside: return language.t("outside the input", "fora da entrada")
        case .end:
            return input.isEmpty
                ? language.t("in an empty input", "numa entrada vazia")
                : language.t("at the end of the input", "no fim da entrada")
        case .character(let index):
            let character = Array(input)[index]
            switch character {
            case " ": return language.t("at a space", "num espaço")
            case "\t": return language.t("at a tab", "numa tabulação")
            case "\n", "\r", "\r\n": return language.t("at a line break", "numa quebra de linha")
            default: return language.t("at “\(character)”", "em “\(character)”")
            }
        }
    }

    /// In a long input only the passages around the marks remain; the cuts become ellipses.
    nonisolated static func excerpt(count: Int, around indices: [Int]) -> [Range<Int>] {
        guard count > 400, !indices.isEmpty else { return [0..<count] }
        let reach = 120
        return indices.sorted().reduce(into: []) { ranges, index in
            let near = max(0, index - reach)..<min(count, index + reach)
            if let last = ranges.last, near.lowerBound <= last.upperBound {
                ranges[ranges.count - 1] = last.lowerBound..<max(last.upperBound, near.upperBound)
            } else {
                ranges.append(near)
            }
        }
    }

    private static func text(_ input: String, marks: [(place: InputPlace, mark: InputMark)], language: AppLanguage) -> Text {
        let characters = Array(input)
        var byIndex: [Int: InputMark] = [:]
        for (place, mark) in marks {
            switch place {
            case .character(let index): byIndex[index] = byIndex[index] ?? mark
            case .end: byIndex[characters.count] = byIndex[characters.count] ?? mark
            case .outside: break
            }
        }
        if characters.isEmpty, byIndex.isEmpty { return Text(visibleInput(input, language: language)) }

        var text = Text(verbatim: "")
        var plain = ""
        func flush() {
            // The space before a cell belongs to the previous letter, so the border doesn't touch it.
            if let last = plain.last {
                text = Text("\(text)\(Text(verbatim: String(plain.dropLast())))\(Text(verbatim: String(last)).kerning(InputMark.gap))")
            }
            plain = ""
        }
        let ranges = excerpt(count: characters.count, around: Array(byIndex.keys))
        for range in ranges {
            if range.lowerBound > 0 { plain += " … " }
            for index in range.lowerBound..<(range.upperBound == characters.count ? characters.count + 1 : range.upperBound) {
                let character = index < characters.count ? characters[index] : nil
                let breaks = character?.isNewline == true
                if let mark = byIndex[index] {
                    flush()
                    let glyph = character.map { $0 == " " ? "·" : visibleCharacter($0) } ?? "\u{00A0}"
                    let cell = Text(verbatim: glyph).kerning(InputMark.gap).bold().customAttribute(mark)
                    text = Text("\(text)\(cell)")
                } else if let character {
                    plain += visibleCharacter(character)
                }
                // The newline that ends the input already shows in the symbol; another line would be empty.
                if breaks, index + 1 < characters.count || byIndex[characters.count] != nil { plain += "\n" }
            }
        }
        if let last = ranges.last, last.upperBound < characters.count { plain += " …" }
        return Text("\(text)\(Text(verbatim: plain))")
    }
}

private enum InputMark: TextAttribute {
    case stopped, expected, agreed

    static let gap: CGFloat = 3

    var color: Color { self == .stopped ? Theme.fail : Theme.pass }

    var symbol: String {
        switch self {
        case .stopped: "xmark.octagon.fill"
        case .expected: "flag"
        case .agreed: "checkmark.circle.fill"
        }
    }
}

/// Draws each mark's cell behind the character: filled where it stopped, dashed where it should have.
private struct MarkRenderer: TextRenderer {
    var displayPadding: EdgeInsets { EdgeInsets(top: 3, leading: 3, bottom: 3, trailing: 3) }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        for line in layout {
            // A symbol from another font (␍↵) splits the character into more than one piece:
            // there's only one cell.
            var cells: [InputMark: CGRect] = [:]
            for run in line {
                guard let mark = run[InputMark.self] else { continue }
                let bounds = run.typographicBounds.rect
                cells[mark] = cells[mark]?.union(bounds) ?? bounds
            }
            for (mark, bounds) in cells {
                let cell = bounds.offsetBy(dx: -InputMark.gap / 2, dy: 0).insetBy(dx: 0.5, dy: -1)
                let shape = Path(roundedRect: cell, cornerRadius: 3)
                context.fill(shape, with: .color(mark.color.opacity(mark == .expected ? 0.1 : 0.26)))
                context.stroke(shape, with: .color(mark.color), style: StrokeStyle(lineWidth: 1, dash: mark == .expected ? [2.5, 2] : []))
            }
            context.draw(line)
        }
    }
}

/// An invisible character, with a symbol in its place.
private func visibleCharacter(_ character: Character) -> String {
    switch character {
    case "\n": "↵"
    case "\r\n": "␍↵"
    case "\r": "␍"
    case "\t": "⇥"
    default: String(character)
    }
}

/// Shows spaces and line breaks in inputs so tests like " 12:30" remain visible.
func visibleInput(_ s: String, language: AppLanguage) -> String {
    s.isEmpty ? language.t("(empty)", "(vazio)") : s.map(visibleCharacter).joined()
}
