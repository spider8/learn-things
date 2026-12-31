import EditorCore
import LearnCore
import LearnUI
import SwiftUI

// Part 1: the math of the structures. The array that doubles, the search over the lines and the
// cost of each action.

enum StorageFigure: String, FigureGroup {
    case growthCost = "growth-cost", rowSearch = "row-search"

    var body: some View {
        switch self {
        case .growthCost: GrowthCostFigure()
        case .rowSearch: RowSearchFigure()
        }
    }
}

/// The same text typed into two arrays, one that doubles and one that grows 16 slots at a time.
private struct GrowthCostFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var letters = 640

    private static let most = 1000
    private static let doubling = FigureInk.motion
    private static let fixed = Theme.warn

    var body: some View {
        let double = GrowthSketch(letters: letters, doubling: true), fixed = GrowthSketch(letters: letters, doubling: false)
        VStack(spacing: 18) {
            NamedSlider(label: lang.t("Letters typed", "Letras digitadas"), value: $letters, range: 0...Self.most, text: lang.number(letters), widest: "8.888")
            VStack(alignment: .leading, spacing: 14) {
                array(lang.t("Double", "Dobrar"), double, cuts: cuts(doubling: true), tint: Self.doubling)
                array(lang.t("16 more cells", "Mais 16 células"), fixed, cuts: cuts(doubling: false), tint: Self.fixed)
            }
            VStack(alignment: .leading, spacing: 8) {
                LabelText(lang.t("Characters copied so far", "Caracteres copiados até aqui"))
                chart
                    .frame(height: 170 * scale.figureScale)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(lang.t("After \(lang.many(letters, "letter", "letters", "letra", "letras")): \(lang.many(double.copied, "copy", "copies", "cópia", "cópias")) when doubling, \(lang.number(fixed.copied)) when adding 16 cells",
                                               "Depois de \(lang.many(letters, "letter", "letters", "letra", "letras")): \(lang.many(double.copied, "copy", "copies", "cópia", "cópias")) dobrando, \(lang.number(fixed.copied)) somando 16 células"))
            }
        }
    }

    /// The array as a bar: full up to the letters, empty up to the capacity, with a cut where it
    /// has already grown.
    private func array(_ name: String, _ sketch: GrowthSketch, cuts: [Int], tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { title(name, tint); Spacer(minLength: 8); facts(sketch) }
                VStack(alignment: .leading, spacing: 3) { title(name, tint); facts(sketch) }
            }
            GeometryReader { proxy in
                let unit = proxy.size.width / 1024, shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
                ZStack(alignment: .leading) {
                    shape.strokeBorder(tint.opacity(0.65), style: StrokeStyle(lineWidth: 1, dash: [3, 3])).frame(width: max(CGFloat(sketch.capacity) * unit, 4))
                    shape.fill(tint.opacity(0.45)).frame(width: CGFloat(letters) * unit)
                    ForEach(cuts, id: \.self) { size in
                        Rectangle().fill(tint).frame(width: 1).offset(x: CGFloat(size) * unit)
                    }
                }
                .animation(.snappy, value: sketch.capacity)
            }
            .frame(height: 20 * scale.figureScale)
        }
        .accessibilityElement(children: .combine)
    }

    private func title(_ name: String, _ tint: Color) -> some View {
        HStack(spacing: 7) {
            RoundedRectangle(cornerRadius: 2).fill(tint).frame(width: 10, height: 10)
            Tag(name, color: Theme.text, size: 13, weight: .semibold)
        }
    }

    private func facts(_ sketch: GrowthSketch) -> some View {
        ZStack(alignment: .leading) {
            // The two rows wrap together, and neither one jumps when the number grows.
            facts(grows: 62, copied: 31_248, empty: 888).hidden()
            facts(grows: sketch.grows, copied: sketch.copied, empty: sketch.capacity - letters)
        }
    }

    private func facts(grows: Int, copied: Int, empty: Int) -> some View {
        Tag(lang.t("grew \(grows)×  ·  copied \(lang.number(copied))  ·  \(empty) empty",
                   "cresceu \(grows)×  ·  copiou \(lang.number(copied))  ·  \(empty) \(empty == 1 ? "vazia" : "vazias")"), size: 12)
    }

    /// The sizes the array has had.
    private func cuts(doubling: Bool) -> [Int] {
        (0...letters).map { GrowthSketch(letters: $0, doubling: doubling).capacity }.reduce(into: []) { sizes, size in
            if sizes.last != size { sizes.append(size) }
        }.dropLast()
    }

    /// The two sums along the typing, on the same scale.
    private var chart: some View {
        let top = 32_000.0
        return GeometryReader { proxy in
            let size = proxy.size
            let place = { (n: Int, copies: Int) in CGPoint(x: size.width * CGFloat(n) / CGFloat(Self.most), y: size.height * (1 - CGFloat(copies) / top)) }
            ZStack(alignment: .topLeading) {
                ForEach([0, 10_000, 20_000, 30_000], id: \.self) { value in
                    let y = place(0, value).y
                    Rectangle().fill(Theme.hairline).frame(height: 1).offset(y: y)
                    if value > 0 { Tag(lang.number(value), color: Theme.tertiary, size: 10.5).offset(y: y + 2) }
                }
                line(false, upTo: letters, place).stroke(Self.fixed, style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))
                line(true, upTo: letters, place).stroke(Self.doubling, style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))
                ForEach([false, true], id: \.self) { doubling in
                    let copied = GrowthSketch(letters: letters, doubling: doubling).copied, end = place(letters, copied)
                    let left = end.x > size.width * 0.6
                    Circle().fill(doubling ? Self.doubling : Self.fixed).frame(width: 8, height: 8).position(end)
                    Tag(lang.number(copied), color: doubling ? Self.doubling : Self.fixed, size: 12, weight: .bold)
                        .frame(width: 80, alignment: left ? .trailing : .leading)
                        .position(x: end.x + (left ? -50 : 50), y: end.y - (doubling ? 9 : 11) * scale.figureScale)
                        .opacity(copied == 0 ? 0 : 1)
                }
            }
        }
    }

    private func line(_ doubling: Bool, upTo letters: Int, _ place: (Int, Int) -> CGPoint) -> Path {
        Path { path in
            path.move(to: place(0, 0))
            var before = 0
            for n in stride(from: 0, through: letters, by: 1) {
                let copied = GrowthSketch(letters: n, doubling: doubling).copied
                guard copied != before || n == letters else { continue }
                path.addLine(to: place(n, before))
                path.addLine(to: place(n, copied))
                before = copied
            }
        }
    }
}

/// The binary search over the line starts, one comparison per step.
private struct RowSearchFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var position = 100
    @State private var roundsUp = true

    var body: some View {
        let search = RowSearchSketch(position, roundsUp: roundsUp)
        VStack(spacing: 16) {
            FlowLayout(spacing: 16) {
                NamedSlider(label: lang.t("Position", "Posição"), value: $position, range: 0...200, text: "\(position)", widest: "888")
                    .frame(maxWidth: 300)
                FigurePicker(label: lang.t("Rounding", "Arredondamento"), selection: $roundsUp, options: [
                    (true, lang.t("middle rounds up", "meio para cima")), (false, lang.t("middle rounds down", "meio para baixo")),
                ])
            }
            FigureSteps(notes: notes(search), pace: .milliseconds(2200)) { step in
                row(search, step: step)
            }
            .id("\(position) \(roundsUp)")
        }
    }

    private func notes(_ search: RowSearchSketch) -> [String] {
        let starts = RowSearchSketch.starts, p = search.position
        let turns = search.turns.map { turn in
            let value = starts[turn.mid]
            return turn.fits
                ? lang.t("The middle is line \(turn.mid), and `\(value) ≤ \(p)`: it starts before the position. The lines above it are out: `lo = \(turn.mid)`.",
                         "O meio é a linha \(turn.mid), e `\(value) ≤ \(p)`: ela começa antes da posição. As de cima saem: `lo = \(turn.mid)`.")
                : lang.t("The middle is line \(turn.mid), and `\(value) > \(p)`: it starts after the position. It and the ones below are out: `hi = \(turn.mid - 1)`.",
                         "O meio é a linha \(turn.mid), e `\(value) > \(p)`: ela começa depois da posição. Ela e as de baixo saem: `hi = \(turn.mid - 1)`.")
        }
        let end = search.row.map { row in
            lang.t("One line is left: position \(p) is in line **\(row)**, column \(p) − \(starts[row]) = **\(p - starts[row])**. It took **\(turns.count)** comparisons for 16 lines.",
                   "Sobrou uma: a posição \(p) está na linha **\(row)**, coluna \(p) − \(starts[row]) = **\(p - starts[row])**. Foram **\(turns.count)** comparações para 16 linhas.")
        } ?? {
            let last = search.turns.last!
            return lang.t("Two lines are left, and the middle of \(last.lo) and \(last.lo + 1) rounds down to \(last.lo). `lo = \(last.lo)` changes nothing, and the search **never ends**.",
                          "Sobraram duas, e o meio entre \(last.lo) e \(last.lo + 1) arredonda para \(last.lo). `lo = \(last.lo)` não muda nada, e a busca **nunca termina**.")
        }()
        return turns + [end]
    }

    private func row(_ search: RowSearchSketch, step: Int) -> some View {
        let done = step == search.turns.count
        let turn = done ? nil : search.turns[step]
        let lo = turn?.lo ?? search.row ?? search.turns.last!.lo, hi = turn?.hi ?? search.row ?? search.turns.last!.hi
        return Measured { width in
            let wide = width >= 16 * 38 * scale.figureScale
            let cell = min((width + 3) / (wide ? 16 : 8) - 3, 46 * scale.figureScale)
            VStack(spacing: 10) {
                ForEach(wide ? [0..<16] : [0..<8, 8..<16], id: \.self) { range in
                    HStack(spacing: 3) {
                        ForEach(range, id: \.self) { i in
                            let inside = (lo...hi).contains(i), middle = i == turn?.mid
                            let leaves = turn.map { inside && ($0.fits ? i < $0.mid : i >= $0.mid) } ?? false
                            VStack(spacing: 3) {
                                Tag("\(i)", color: inside ? Theme.secondary : Theme.tertiary, size: 10.5)
                                value(RowSearchSketch.starts[i], inside: inside, middle: middle, leaves: leaves, found: done && search.row == i)
                                    .frame(width: cell, height: 32 * scale.figureScale)
                                marks(i, lo: lo, mid: turn?.mid, hi: hi, done: done && search.row != nil)
                            }
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Lines \(lo) to \(hi) are still in the search", "As linhas \(lo) a \(hi) ainda estão na busca"))
    }

    private func value(_ start: Int, inside: Bool, middle: Bool, leaves: Bool, found: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        let tint = found ? Theme.pass : middle ? FigureInk.count : FigureInk.motion
        return shape.fill(inside ? tint.opacity(found || middle ? 0.28 : leaves ? 0.05 : 0.14) : Theme.fill)
            .overlay(shape.strokeBorder(inside ? tint.opacity(found || middle ? 0.95 : 0.4) : Theme.hairline, style: StrokeStyle(lineWidth: found || middle ? 1.75 : 1, dash: leaves && !middle ? [3, 3] : [])))
            .overlay { Tag("\(start)", color: inside ? Theme.text : Theme.tertiary, size: 13, weight: inside ? .semibold : .regular) }
            .opacity(inside ? 1 : 0.55)
    }

    private func marks(_ i: Int, lo: Int, mid: Int?, hi: Int, done: Bool) -> some View {
        VStack(spacing: 0) {
            if done {
                Tag(i == lo ? lang.t("found", "achou") : " ", color: Theme.pass, weight: .semibold)
            } else {
                let names = [i == lo ? "lo" : nil, i == mid ? "mid" : nil, i == hi ? "hi" : nil].compactMap { $0 }
                ForEach(names, id: \.self) { Tag($0, color: $0 == "mid" ? FigureInk.count : FigureInk.motion, weight: .semibold, mono: true) }
            }
        }
        .frame(width: 1, height: 30 * scale.figureScale, alignment: .top)
    }
}

/// How many memory slots each structure reads to find the place and writes to change the text.
struct CostsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var action = CostSketch.Action.letter
    @State private var characters = 1_000_000

    private static let ticks: [Double] = [1, 1e3, 1e6, 1e9, 1e12]
    private static let most = 14.2
    private static let find = FigureInk.motion
    private static let change = Theme.warn

    var body: some View {
        VStack(spacing: 14) {
            FlowLayout(spacing: 12) {
                FigurePicker(label: lang.t("Action", "Ação"), selection: $action, options: CostSketch.Action.allCases.map { ($0, name($0)) })
                FigurePicker(label: lang.t("File size", "Tamanho do arquivo"), selection: $characters, options: [(10_000, "10 KB"), (1_000_000, "1 MB"), (100_000_000, "100 MB")])
            }
            VStack(alignment: .leading, spacing: 12) {
                FlowLayout(spacing: 16) {
                    legend(Self.find, lang.t("cells read to find the place", "células lidas para achar o lugar"))
                    legend(Self.change, lang.t("cells written to change it", "células escritas para mudar"))
                }
                Measured { width in
                    let label = 108 * scale.figureScale, value = 74 * scale.figureScale
                    let room = width - label - value
                    VStack(spacing: 8) {
                        ForEach(CostSketch.Structure.allCases, id: \.self) { structure in
                            let cost = CostSketch(structure, action, characters: characters)
                            HStack(spacing: 0) {
                                FigureTitle(name(structure)).frame(width: label, alignment: .leading)
                                VStack(alignment: .leading, spacing: 3) {
                                    bar(cost.find, Self.find, room: room, value: value)
                                    bar(cost.change, Self.change, room: room, value: value)
                                }
                                .frame(width: room + value, alignment: .leading)
                            }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(lang.t("\(name(structure)): \(lang.short(cost.find)) \(cost.find == 1 ? "cell" : "cells") to find, \(lang.short(cost.change)) to change",
                                                       "\(name(structure)): \(lang.short(cost.find)) \(cost.find == 1 ? "célula" : "células") para achar, \(lang.short(cost.change)) para mudar"))
                        }
                        axis(label: label, room: room)
                    }
                    .background(alignment: .topLeading) { grid(label: label, room: room) }
                }
            }
            FigureNote(note(action), reserving: CostSketch.Action.allCases.map(note), lines: .center)
                .frame(maxWidth: 560)
        }
        .motionSafeAnimation(.snappy, value: action)
        .motionSafeAnimation(.snappy, value: characters)
    }

    private func x(_ cells: Double, room: CGFloat) -> CGFloat { room * log10(cells + 0.0001).clamped(0, Self.most) / Self.most }

    private func bar(_ cells: Double, _ tint: Color, room: CGFloat, value: CGFloat) -> some View {
        HStack(spacing: 6) {
            Capsule().fill(tint.opacity(0.75)).frame(width: cells == 0 ? 0 : max(x(cells, room: room), 4), height: 9 * scale.figureScale)
            Tag(lang.short(cells), color: cells == 0 ? Theme.tertiary : Theme.text, weight: cells == 0 ? .regular : .semibold)
                .contentTransition(.numericText())
        }
        .frame(height: 14 * scale.figureScale)
    }

    private func axis(label: CGFloat, room: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            Color.clear.frame(height: 16 * scale.figureScale)
            ForEach(Self.ticks, id: \.self) { tick in
                Tag(lang.short(tick == 1e3 ? 1000 : tick), color: Theme.tertiary, size: 10.5).frame(width: 1).offset(x: label + x(tick, room: room))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityHidden(true)
    }

    private func grid(label: CGFloat, room: CGFloat) -> some View {
        ForEach(Self.ticks, id: \.self) { tick in
            Rectangle().fill(Theme.hairline).frame(width: 1).padding(.bottom, 20 * scale.figureScale).offset(x: label + x(tick, room: room))
        }
    }

    private func legend(_ tint: Color, _ text: String) -> some View {
        HStack(spacing: 6) {
            Capsule().fill(tint.opacity(0.75)).frame(width: 16, height: 8)
            FigureNote(text)
        }
    }

    private func name(_ action: CostSketch.Action) -> String {
        switch action {
        case .letter: lang.t("One more letter", "Mais uma letra")
        case .enter: lang.t("Enter in the middle", "Enter no meio")
        case .travel: lang.t("Go to the end and type", "Ir ao fim e digitar")
        case .everywhere: lang.t("Edit the whole file", "Editar o arquivo todo")
        }
    }

    private func name(_ structure: CostSketch.Structure) -> String {
        switch structure {
        case .string: lang.t("One string", "Uma string")
        case .lines: lang.t("Array of lines", "Array de linhas")
        case .gap: "Gap buffer"
        case .pieces: "Piece table"
        case .index: lang.t("Line index", "Índice das linhas")
        }
    }

    private func note(_ action: CostSketch.Action) -> String {
        switch action {
        case .letter: lang.t("In the middle of the file, where the last letter went. Only the string copies the whole text; the gap buffer already has the gap there.",
                             "No meio do arquivo, onde a última letra entrou. Só a string copia o texto inteiro; o gap buffer já está com o buraco ali.")
        case .enter: lang.t("The array of lines moves every line below down one place. For the others a newline is one more letter.",
                            "O array de linhas desce uma célula todas as linhas de baixo. Para as outras estruturas, a quebra é mais uma letra.")
        case .travel: lang.t("The gap buffer pays for the trip: the gap crosses the whole text. The line index has no start left to shift.",
                             "O gap buffer paga a viagem: o buraco atravessa o texto inteiro. O índice das linhas não tem mais começo para somar.")
        case .everywhere: lang.t("A new letter every 100 characters, from start to end. The gap crosses the text once; the list of pieces is walked from the start at every edit.",
                                 "Uma letra nova a cada 100 caracteres, do começo ao fim. O buraco atravessa o texto uma vez; a lista de pedaços é percorrida do começo a cada edição.")
        }
    }
}

private extension Double {
    func clamped(_ low: Double, _ high: Double) -> Double { Swift.min(Swift.max(self, low), high) }
}
