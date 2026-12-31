import LearnCore
import LearnUI
import SwiftUI

// Line breaking: the greedy one, which the learner stretches by the edge, and it next to the best
// set of lines.

/// A text broken into a column. The words are always the same shapes: when they change line, they move.
private struct BrokenText: View {
    @Environment(\.appLanguage) private var lang
    let text: MeasuredText
    let lines: [MeasuredText.Line]
    let limit: Double
    let zoom: CGFloat
    /// The lines the drawing reserves.
    let reserve: Int
    /// The word that did not fit, dashed where it would end.
    var ghosts = false
    /// The words that change line between the two columns.
    var lit: Set<Int> = []

    static let lineHeight: CGFloat = 20

    var body: some View {
        let step = Self.lineHeight * zoom
        let places = spots
        PageBoard(CGFloat(limit) * zoom, CGFloat(reserve) * step) {
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                let y = CGFloat(index) * step, end = CGFloat(line.width) * zoom
                if index < lines.count - 1 {
                    PageHatch(gap: 5).stroke(Theme.fail.opacity(ghosts ? 0 : 0.6), lineWidth: 1).background(Theme.fail.opacity(ghosts ? 0.26 : 0.14))
                        .pinned(CGRect(x: end, y: y + 2, width: CGFloat(limit) * zoom - end, height: step - 4))
                    // The hanging space, which does not count in the width.
                    RoundedRectangle(cornerRadius: 1).stroke(TokenPalette.string, style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
                        .pinned(CGRect(x: end, y: y + 4, width: CGFloat(MeasuredText.space) * zoom, height: step - 8))
                }
                if ghosts, index < lines.count - 1 { ghost(line, y: y, step: step) }
            }
            ForEach(text.words.indices, id: \.self) { index in
                PageText(text: text.words[index].text, size: 16 * zoom, bold: false, color: lit.contains(index) ? TokenPalette.op : Theme.text)
                    .pinned(places[index].x * zoom, places[index].y * step + 14.5 * zoom, baseline: true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lines.map { text.words[$0.range].map(\.text).joined(separator: " ") }.joined(separator: " / "))
    }

    /// The x of each word and the line it is on.
    private var spots: [CGPoint] {
        var spots: [CGPoint] = []
        for (row, line) in lines.enumerated() {
            var x = 0.0
            for index in line.range {
                spots.append(CGPoint(x: x, y: Double(row)))
                x += text.words[index].width
            }
        }
        return spots
    }

    private func ghost(_ line: MeasuredText.Line, y: CGFloat, step: CGFloat) -> some View {
        let next = text.words[line.range.upperBound]
        let start = CGFloat(line.width + MeasuredText.space) * zoom
        let last = line.range.upperBound == text.words.count - 1
        return RoundedRectangle(cornerRadius: 3).stroke(Theme.tertiary, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            .overlay { PageText(text: next.text, size: 16 * zoom, color: Theme.tertiary) }
            .pinned(CGRect(x: start, y: y + 1, width: CGFloat(next.width - (last ? 0 : MeasuredText.space)) * zoom, height: step - 2))
    }
}

// MARK: - Greedy

struct GreedyLinesFigure: View {
    enum Example { case paragraph, space }

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var example = Example.paragraph
    @State private var limit: Double?
    @State private var grabbed: Double?

    private var text: MeasuredText { example == .paragraph ? .paragraph(lang) : .hanging }
    private var range: ClosedRange<Double> { example == .paragraph ? 150...320 : 36...72 }
    private var column: Double { limit ?? (example == .space ? 43 : lang == .pt ? 202 : 223) }
    private var step: Double { example == .paragraph ? 1 : 0.125 }

    var body: some View {
        let lines = text.greedy(column)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Text", "Texto"), selection: $example, options: [
                (.paragraph, lang.t("a paragraph", "um parágrafo")), (.space, lang.t("the space that hangs", "o espaço pendurado")),
            ])
            .onChange(of: example) { limit = nil }
            PageKnob(label: lang.t("column", "coluna"), value: Binding { column } set: { limit = $0 }, range: range, step: step, text: "\(lang.pixels(column, 3)) px", tint: EngineInk.layout)
            FigureWidth { width in drawing(lines, width: width) }
                .animation(still ? nil : .spring(duration: 0.35, bounce: 0.18), value: lines.map(\.range))
            PageSum(terms: sum(lines))
            FigureNote(note(lines), reserving: notes, lines: .center).frame(maxWidth: 560)
        }
    }

    private func drawing(_ lines: [MeasuredText.Line], width: CGFloat) -> some View {
        let side = 40 * scale.figureScale
        // Fits the widest column and the longest word left out of it.
        let room = range.upperBound + (example == .paragraph ? 64 : 22)
        let zoom = min((width - side) / room, example == .paragraph ? 1.5 : 3.6)
        let reserve = text.greedy(range.lowerBound).count
        let step = BrokenText.lineHeight * zoom, tall = CGFloat(reserve) * step
        return PageBoard(room * zoom + side, tall + 8) {
            Rectangle().fill(EngineInk.layout.opacity(0.07)).pinned(CGRect(x: 0, y: 0, width: column * zoom, height: tall + 8))
            Rectangle().fill(EngineInk.layout.opacity(0.6)).pinned(CGRect(x: 0, y: 0, width: 1.5, height: tall + 8))
            BrokenText(text: text, lines: lines, limit: column, zoom: zoom, reserve: reserve, ghosts: true).pinned(0, 4)
            ForEach(Array(lines.dropLast().enumerated()), id: \.offset) { index, line in
                PageLabel(lang.pixels(column - line.width, 1), color: Theme.fail, strong: true)
                    .pinned(max(line.width + text.words[line.range.upperBound].width + 4, column) * zoom + 9, 4 + (CGFloat(index) + 0.5) * step, .leading)
            }
            grip(tall + 8, zoom: zoom).pinned(column * zoom, 0, .top)
        }
    }

    /// The column edge, which can be dragged.
    private func grip(_ height: CGFloat, zoom: CGFloat) -> some View {
        ZStack(alignment: .bottom) {
            Rectangle().fill(EngineInk.layout).frame(width: 2)
            Capsule().fill(EngineInk.layout).frame(width: 9, height: 30).padding(.bottom, 8)
        }
        .frame(width: 24, height: height)
        .contentShape(Rectangle())
        .pointerStyle(.columnResize)
        .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global).onChanged { drag in
            let start = grabbed ?? column
            grabbed = start
            let value = start + drag.translation.width / zoom
            limit = min(max((value / step).rounded() * step, range.lowerBound), range.upperBound)
        }.onEnded { _ in grabbed = nil })
        .accessibilityHidden(true)
    }

    /// The sum that decided the first line: the next word, with its space left out.
    private func sum(_ lines: [MeasuredText.Line]) -> [(text: String, color: Color?)] {
        guard example == .space else {
            let first = lines[0]
            guard first.range.upperBound < text.words.count else { return [(lang.pixels(first.width), Theme.text), (" ≤ ", nil), (lang.pixels(column), EngineInk.layout)] }
            let next = text.words[first.range.upperBound]
            let wanted = first.width + next.width
            return [(lang.pixels(first.width), Theme.text), (" + ", nil), ("“\(next.text)” \(lang.pixels(next.width))", Theme.secondary),
                    (" = ", nil), (lang.pixels(wanted), Theme.fail), (" > ", nil), (lang.pixels(column), EngineInk.layout)]
        }
        if lines.count == 1 {
            return [(text.words.map { lang.pixels($0.width) }.joined(separator: " + "), Theme.text), (" = ", nil), (lang.pixels(lines[0].width), Theme.text),
                    (" ≤ ", nil), (lang.pixels(column, 3), EngineInk.layout)]
        }
        let two = 2 * text.words[0].width
        let fits = lines[0].range.count > 1
        return [("23,18 + 23,18".replacingOccurrences(of: ",", with: lang == .pt ? "," : "."), Theme.text), (" − ", nil), (lang.pixels(MeasuredText.space), TokenPalette.string), (" = ", nil),
                (lang.pixels(two - MeasuredText.space), fits ? Theme.text : Theme.fail), (fits ? " ≤ " : " > ", nil), (lang.pixels(column, 3), EngineInk.layout)]
    }

    private func note(_ lines: [MeasuredText.Line]) -> String {
        if example == .paragraph { return notes[0] }
        return lines.count == 1 ? notes[2] : lines[0].range.count > 1 ? notes[1] : notes[3]
    }

    private var notes: [String] {
        [lang.t("Dashed, the word that did not fit and went down. In red, the room each line left behind.",
                "Tracejada, a palavra que não coube e desceu. Em vermelho, a sobra que cada linha deixou."),
         lang.t("Each `TA` is 23.18 with its space. In green, the space at the end: it hangs outside, and only its 4 pixels come off.",
                "Cada `TA` mede 23,18 com o espaço. Em verde, o espaço do fim: ele fica pendurado para fora, e só os 4 pixels dele saem da conta."),
         lang.t("At this width all three `TA` fit on one line. The text ends there, with no space to hang.",
                "Nesta largura os três `TA` cabem numa linha só. O texto acaba ali, sem espaço para ficar pendurado."),
         lang.t("Even with the 4 pixels of the space off, two `TA` do not fit: each one gets a line.",
                "Mesmo sem os 4 pixels do espaço, dois `TA` não cabem: cada um fica com uma linha.")]
    }
}

// MARK: - Greedy and the best set

struct GreedyVersusOptimalFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var limit: Double?

    private static let range = 140.0...240.0
    private var column: Double { limit ?? (lang == .pt ? 202 : 223) }

    var body: some View {
        let text = MeasuredText.paragraph(lang)
        let greedy = text.greedy(column), best = text.best(column)
        let same = greedy.map(\.range) == best.map(\.range)
        let moved = Set(text.words.indices.filter { word in
            greedy.firstIndex { $0.range.contains(word) } != best.firstIndex { $0.range.contains(word) }
        })
        VStack(spacing: 14) {
            PageKnob(label: lang.t("column", "coluna"), value: Binding { column } set: { limit = $0 }, range: Self.range, text: "\(Int(column)) px", tint: EngineInk.layout)
            FigureWidth { width in
                let zoom = min((width - 22) / 2 / Self.range.upperBound, 1.35)
                let reserve = max(text.greedy(Self.range.lowerBound).count, text.best(Self.range.lowerBound).count)
                HStack(alignment: .top, spacing: 22) {
                    side(lang.t("greedy", "com gula"), text, greedy, zoom, reserve, lit: moved)
                    side(lang.t("the best set", "o melhor conjunto"), text, best, zoom, reserve, lit: moved)
                }
            }
            .animation(still ? nil : .spring(duration: 0.35, bounce: 0.15), value: column)
            FigureNote(note(same), reserving: [note(true), note(false)], lines: .center).frame(maxWidth: 540)
        }
    }

    private func note(_ same: Bool) -> String {
        same ? lang.t("At this width both break the same way. Keep looking.", "Nesta largura as duas quebram igual. Continue procurando.")
            : lang.t("The words in color change lines. The best set gives up room above to close a bigger hole below.",
                     "As palavras coloridas mudam de linha. O melhor conjunto deixa sobra em cima para fechar um buraco maior embaixo.")
    }

    private func side(_ title: String, _ text: MeasuredText, _ lines: [MeasuredText.Line], _ zoom: CGFloat, _ reserve: Int, lit: Set<Int>) -> some View {
        let wide = CGFloat(Self.range.upperBound) * zoom
        return VStack(alignment: .leading, spacing: 8) {
            FigureTitle(title).fixedSize()
            BrokenText(text: text, lines: lines, limit: column, zoom: zoom, reserve: reserve, lit: lit)
                .background(alignment: .leading) { Rectangle().fill(EngineInk.layout.opacity(0.07)).overlay(alignment: .trailing) { Rectangle().fill(EngineInk.layout).frame(width: 1.5) } }
            squares(lines, zoom: zoom, wide: wide)
            HStack(spacing: 5) {
                PageLabel(lang.t("price", "preço"), size: 12)
                PageLabel("\(Int(MeasuredText.price(lines, column).rounded()))", color: Theme.fail, size: 15, strong: true)
            }
        }
        .frame(width: wide, alignment: .leading)
    }

    /// Each line pays a square with a side equal to its leftover space, at the text's scale.
    private func squares(_ lines: [MeasuredText.Line], zoom: CGFloat, wide: CGFloat) -> some View {
        HStack(alignment: .bottom, spacing: 5) {
            ForEach(Array(lines.dropLast().enumerated()), id: \.offset) { _, line in
                let left = max(column - line.width, 0), side = max(CGFloat(left) * zoom, 1)
                Rectangle().fill(Theme.fail.opacity(0.3)).overlay(Rectangle().strokeBorder(Theme.fail.opacity(0.8)))
                    .overlay { if side > 26 { PageLabel(lang.pixels(left, 1), color: Theme.fail, size: 10.5, strong: true) } }
                    .frame(width: side, height: side)
            }
        }
        .frame(width: wide, height: 62 * zoom, alignment: .bottomLeading)
        .accessibilityHidden(true)
    }
}
