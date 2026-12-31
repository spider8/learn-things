import LearnCore
import LearnUI
import SwiftUI

/// Text turning into lines: measure, break and stack.
enum LineFigures: String, FigureGroup {
    case advances = "advances-and-kerning"
    case greedy = "greedy-lines"
    case optimal = "greedy-vs-optimal"
    case anatomy = "line-anatomy"

    var body: some View {
        switch self {
        case .advances: AdvancesFigure()
        case .greedy: GreedyLinesFigure()
        case .optimal: GreedyVersusOptimalFigure()
        case .anatomy: LineAnatomyFigure()
        }
    }
}

// MARK: - Advance and kerning

/// Two Times letters in font units, 2048 per square. The test compares them with `fonts.ts`.
struct LetterPair: Hashable {
    let text: String
    let advances: [Int]
    let kerning: Int
    /// The advance of the single glyph that replaces the two letters.
    var ligature: Int?

    static let upem = 2048
    static let all = [
        LetterPair(text: "AV", advances: [1479, 1479], kerning: -264), LetterPair(text: "TA", advances: [1251, 1479], kerning: -163),
        LetterPair(text: "To", advances: [1251, 1024], kerning: -143), LetterPair(text: "fi", advances: [682, 569], kerning: 0, ligature: 1139),
        LetterPair(text: "oo", advances: [1024, 1024], kerning: 0),
    ]

    /// What changes the sum of the advances in this pair: kerning or the ligature.
    func units(adjusted: Bool) -> Int { adjusted ? ligature ?? advances[0] + kerning + advances[1] : advances[0] + advances[1] }

    static func pixels(_ units: Int, _ size: Double) -> Double { Double(units) * size / Double(upem) }
}

private struct AdvancesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var pair = LetterPair.all[0]
    @State private var adjusted = true
    @State private var size = 16.0

    var body: some View {
        VStack(spacing: 14) {
            FlowLayout(spacing: 12) {
                FigurePicker(label: lang.t("Pair", "Par"), selection: $pair, options: LetterPair.all.map { ($0, $0.text) })
                FigurePicker(label: lang.t("Rule", "Regra"), selection: $adjusted, options: [
                    (false, lang.t("advances only", "só os avanços")),
                    (true, pair.ligature == nil ? lang.t("with kerning", "com kerning") : lang.t("with the ligature", "com a ligadura")),
                ])
            }
            FigureWidth { width in drawing(em: min(width / 1.7, 150)) }
                .animation(still ? nil : .smooth(duration: 0.45), value: adjusted)
            PageSum(terms: sum)
            FigureNote(note(pair), reserving: LetterPair.all.map(note), lines: .center).frame(maxWidth: 540)
            PageKnob(label: "font-size", value: $size, range: 8...64, text: "\(Int(size))px")
        }
    }

    /// `em` is the side of the font square in the drawing.
    private func drawing(em: CGFloat) -> some View {
        let unit = em / CGFloat(LetterPair.upem)
        let base = em * 0.86, wide = 1.5 * em
        let total = CGFloat(pair.units(adjusted: adjusted)) * unit
        let left = (wide - CGFloat(pair.units(adjusted: false)) * unit) / 2
        let first = CGFloat(pair.advances[0]) * unit, second = CGFloat(pair.advances[1]) * unit
        let back = adjusted ? CGFloat(pair.kerning) * unit : 0
        let joined = adjusted && pair.ligature != nil
        let letters = pair.text.map(String.init)
        let row = base + 24
        return PageBoard(wide, row + 62) {
            Rectangle().fill(LineInk.baseline).pinned(CGRect(x: left - 14, y: base, width: wide - 2 * left + 28, height: 1))
            Group {
                PageText(text: letters[0], size: em, color: Theme.text).pinned(left, base, baseline: true)
                PageText(text: letters[1], size: em, color: Theme.text).pinned(left + first + back, base, baseline: true)
            }
            .opacity(joined ? 0 : 1)
            PageText(text: "\u{FB01}", size: em, color: Theme.text).opacity(joined ? 1 : 0).pinned(left, base, baseline: true)
            // The pen: moves one advance, goes back by the kerning, moves the other.
            PenMove(length: joined ? total : first).stroke(LineInk.advance, style: PenMove.style).pinned(CGRect(x: left, y: row - 12, width: 1, height: 12))
            PageLabel(joined ? "\(pair.ligature ?? 0)" : "\(pair.advances[0])", color: LineInk.advance, size: 11.5, strong: true)
                .pinned(left + (joined ? total : first) / 2, row + 4, .top)
            PenMove(length: second).stroke(LineInk.advance, style: PenMove.style).opacity(joined ? 0 : 1)
                .pinned(CGRect(x: left + first + back, y: row - 12 + (back == 0 ? 0 : 24), width: 1, height: 12))
            PageLabel("\(pair.advances[1])", color: LineInk.advance, size: 11.5, strong: true).opacity(joined ? 0 : 1)
                .pinned(left + first + back + second / 2, row + (back == 0 ? 4 : 28), .top)
            PenMove(length: back).stroke(LineInk.back, style: PenMove.style).opacity(back == 0 ? 0 : 1)
                .pinned(CGRect(x: left + first, y: row, width: 1, height: 12))
            PageLabel(lang.pixels(Double(adjusted ? pair.kerning : 0)), color: LineInk.back, size: 11.5, strong: true).opacity(back == 0 ? 0 : 1)
                .pinned(left + first + 6, row + 6, .leading)
            PageSpan().stroke(Theme.text, lineWidth: 1.2).pinned(CGRect(x: left, y: row + 48, width: total, height: 8))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("\(pair.text), \(pair.units(adjusted: adjusted)) units wide", "\(pair.text), \(pair.units(adjusted: adjusted)) unidades de largura"))
    }

    private var sum: [(text: String, color: Color?)] {
        let units = pair.units(adjusted: adjusted)
        var terms: [(text: String, color: Color?)] = adjusted && pair.ligature != nil
            ? [("\(units)", LineInk.advance)]
            : [("(", nil), ("\(pair.advances[0])", LineInk.advance), (" + ", nil), ("\(pair.advances[1])", LineInk.advance)]
                + (adjusted && pair.kerning != 0 ? [(" − ", nil), ("\(-pair.kerning)", LineInk.back)] : []) + [(")", nil)]
        terms += [(" × ", nil), ("\(Int(size))", Theme.text), (" ÷ 2048 = ", nil), (lang.pixels(LetterPair.pixels(units, size)) + " px", Theme.text)]
        return terms
    }

    private func note(_ pair: LetterPair) -> String {
        if pair.ligature != nil {
            return lang.t("A ligature is one drawing with one advance, narrower than the two letters side by side.",
                          "Uma ligadura é um desenho só, com um avanço só, mais estreito que as duas letras lado a lado.")
        }
        return pair.kerning == 0
            ? lang.t("This pair has no kerning in Times: the pen only goes forward.", "Este par não tem kerning na Times: a caneta só anda para a frente.")
            : lang.t("The pen moves the first advance, steps back by the kerning and moves the second.", "A caneta anda o primeiro avanço, volta o kerning e anda o segundo.")
    }
}

enum LineInk {
    static let advance = TokenPalette.identifier
    static let back = Theme.fail
    static let baseline = TokenPalette.op
    static let font = TokenPalette.type
    static let leading = TokenPalette.number
}

/// A horizontal arrow starting at the left edge; negative, it points backwards.
private struct PenMove: Shape {
    var length: CGFloat
    var animatableData: CGFloat { get { length } set { length = newValue } }
    static let style = StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)

    func path(in rect: CGRect) -> Path {
        Path { path in
            guard abs(length) > 4 else { return }
            let tip = rect.minX + length, back: CGFloat = length > 0 ? -5 : 5
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: tip, y: rect.midY))
            path.move(to: CGPoint(x: tip + back, y: rect.midY - 4))
            path.addLine(to: CGPoint(x: tip, y: rect.midY))
            path.addLine(to: CGPoint(x: tip + back, y: rect.midY + 4))
        }
    }
}
