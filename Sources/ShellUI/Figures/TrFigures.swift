import LearnCore
import LearnUI
import SwiftUI

enum TrFigures: String, FigureGroup {
    case map = "tr-map"
    case range = "line-range"

    var body: some View {
        switch self {
        case .map: TrFigure()
        case .range: LineRangeFigure()
        }
    }
}

// MARK: tr

/// What `tr` does with each letter. The test runs `tr`.
nonisolated struct TrSketch: Sendable, Equatable {
    enum Job: String, Sendable { case replace = "", squeeze = "-s ", delete = "-d " }
    enum Fate: Sendable, Equatable {
        /// The position in the first list and in the second.
        case replaced(Int, Int)
        case kept, squeezed, deleted
    }

    let job: Job
    let from: [Character]
    let to: [Character]
    let input: [Character]
    let fates: [Fate]
    let output: [Character]

    init(_ job: Job, _ from: String, _ to: String = "", input: String) {
        let first = Self.expand(from), second = Self.expand(to), letters = Array(input)
        var out: [Character] = []
        self.job = job
        self.from = first
        self.to = second
        self.input = letters
        fates = letters.map { letter in
            switch job {
            case .replace:
                // If the letter repeats in the first list, the last time counts.
                guard let at = first.lastIndex(of: letter), !second.isEmpty else { out.append(letter); return .kept }
                let target = min(at, second.count - 1)
                out.append(second[target])
                return .replaced(at, target)
            case .squeeze:
                if first.contains(letter), out.last == letter { return .squeezed }
                out.append(letter)
                return .kept
            case .delete:
                if first.contains(letter) { return .deleted }
                out.append(letter)
                return .kept
            }
        }
        output = out
    }

    /// `a-d` becomes `abcd`.
    static func expand(_ list: String) -> [Character] {
        let list = Array(list)
        var out: [Character] = [], at = 0
        while at < list.count {
            if at + 2 < list.count, list[at + 1] == "-", let low = list[at].unicodeScalars.first?.value, let high = list[at + 2].unicodeScalars.first?.value, low <= high {
                out += (low...high).compactMap { Unicode.Scalar($0).map(Character.init) }
                at += 3
            } else {
                out.append(list[at])
                at += 1
            }
        }
        return out
    }

    struct Example: Sendable {
        let job: Job
        let from: String
        let to: String
        let input: String
        var command: String { "tr \(job.rawValue)\(from)\(to.isEmpty ? "" : " " + to)" }
    }

    static func examples(_ lang: AppLanguage) -> [Example] {
        [.init(job: .replace, from: lang.t("house", "casa"), to: lang.t("car", "lar"), input: lang.t("house", "casa")),
         .init(job: .replace, from: "an", to: "AN", input: "banana"),
         .init(job: .squeeze, from: "a-c", to: "", input: "aabbcc"),
         .init(job: .delete, from: "l", to: "", input: "hello")]
    }
}

private struct TrFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var index = 0
    @State private var typed: String?

    var body: some View {
        let examples = TrSketch.examples(lang), example = examples[index], text = typed ?? example.input
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Command", "Comando"), selection: Binding { index } set: { index = $0; typed = nil }, options: examples.indices.map { ($0, examples[$0].command) })
            ToolField(lang.t("what comes in", "o que entra"), Binding { text } set: { typed = $0 }, limit: 8, width: 130)
            TrSteps(sketch: TrSketch(example.job, example.from, example.to, input: text)).id("\(index) \(text)")
        }
    }
}

private struct TrSteps: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let sketch: TrSketch

    var body: some View {
        FigureSteps(notes: sketch.input.indices.map(note) + [summary], pace: .milliseconds(1300)) { step in
            board(step).glides(step)
        }
    }

    private func board(_ step: Int) -> some View {
        let unit = scale.figureScale, side = 26 * unit, pitch = side + 5 * unit, labels = 80 * unit, step = min(step, sketch.input.count)
        let hasSecond = sketch.job == .replace
        let rows: [CGFloat] = [0, (hasSecond ? 50 : 79) * unit, 104 * unit, 158 * unit]
        let columns = max(sketch.input.count, sketch.from.count, sketch.to.count, 5)
        let x = { (at: Int) in labels + pitch * CGFloat(at) }
        let now = step < sketch.input.count ? step : nil
        let pair: (Int, Int)? = if let now, case .replaced(let a, let b) = sketch.fates[now] { (a, b) } else { nil }
        let size = CGSize(width: labels + pitch * CGFloat(columns), height: rows[3] + side)
        // Which output cell each input letter lands in.
        let places = sketch.fates.indices.map { at in sketch.fates.prefix(at).count { $0 != .squeezed && $0 != .deleted } }
        return SpotBoard(size.width, size.height) {
            name(lang.t("comes in", "entra"), rows[0], side)
            name(hasSecond ? lang.t("first list", "1ª lista") : lang.t("the list", "a lista"), rows[1], side)
            if hasSecond { name(lang.t("second list", "2ª lista"), rows[2], side) }
            name(lang.t("comes out", "sai"), rows[3], side)
            if hasSecond, !sketch.to.isEmpty {
                ForEach(sketch.from.indices, id: \.self) { at in
                    let target = min(at, sketch.to.count - 1), isLit = pair?.0 == at, isUsed = sketch.from.lastIndex(of: sketch.from[at]) == at
                    Wire(from: CGPoint(x: x(at) + side / 2, y: rows[1] + side), to: CGPoint(x: x(target) + side / 2, y: rows[2]))
                        .stroke(isLit ? ToolInk.now : isUsed ? Theme.secondary : Theme.tertiary, style: StrokeStyle(lineWidth: isLit ? 2.5 : 1, dash: isUsed ? [] : [3, 3]))
                        .spot(CGRect(origin: .zero, size: size))
                }
            }
            ForEach(sketch.from.indices, id: \.self) { at in
                let isLit = pair?.0 == at || (now.map { !hasSecond && sketch.from[at] == sketch.input[$0] } ?? false)
                cell(sketch.from[at], isLit ? ToolInk.now : ToolInk.part(0), side, lit: isLit).spot(x(at), rows[1])
            }
            ForEach(sketch.to.indices, id: \.self) { at in
                cell(sketch.to[at], pair?.1 == at ? ToolInk.now : ToolInk.part(3), side, lit: pair?.1 == at).spot(x(at), rows[2])
            }
            ForEach(sketch.input.indices, id: \.self) { at in
                let isDone = at < step || step == sketch.input.count, fate = sketch.fates[at], leaves = fate != .squeezed && fate != .deleted
                cell(sketch.input[at], at == now ? ToolInk.now : !leaves && isDone ? ToolInk.lost : Theme.secondary, side, lit: at == now)
                    .opacity(isDone && at != now ? 0.55 : 1)
                    .spot(x(at), rows[0])
                if leaves {
                    // The letter comes out of the second list, or straight from the input, and goes
                    // to its cell in the output.
                    let shown = at <= step, start = if case .replaced(_, let target) = fate { CGPoint(x: x(target), y: rows[2]) } else { CGPoint(x: x(at), y: rows[0]) }
                    cell(sketch.output[places[at]], ToolInk.goesOut, side)
                        .opacity(shown ? 1 : 0)
                        .spot(shown ? x(places[at]) : start.x, shown ? rows[3] : start.y)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("comes in", "entra") + ": \(String(sketch.input)); " + lang.t("comes out", "sai") + ": \(String(sketch.output))")
    }

    private func name(_ text: String, _ y: CGFloat, _ side: CGFloat) -> some View { ToolLabel(text).fixedSize().spot(0, y + side / 2, .leading) }

    private func cell(_ char: Character, _ tint: Color, _ side: CGFloat, lit: Bool = true) -> some View {
        ToolText(visibleGlyph(char), size: 14, weight: .semibold).frame(width: side, height: side).toolBox(tint, lit: lit)
    }

    private func note(_ at: Int) -> String {
        let letter = "`\(sketch.input[at])`"
        switch sketch.fates[at] {
        case .replaced(let from, let to):
            let out = "`\(sketch.to[to])`", copies = sketch.from.count { $0 == sketch.input[at] }
            let twice = copies > 1 ? lang.t(" \(letter) is in the first list \(copies) times, and the last one counts.", " \(letter) está \(copies) vezes na primeira lista, e vale a última.") : ""
            return (from == to ? lang.t("\(letter) is number \(from + 1) in the first list: number \(to + 1) of the second comes out, \(out).", "\(letter) é a \(from + 1)ª da primeira lista: sai a \(to + 1)ª da segunda, \(out).")
                : lang.t("\(letter) is number \(from + 1), and the second list only has \(sketch.to.count): its last letter, \(out), comes out.", "\(letter) é a \(from + 1)ª, e a segunda lista só tem \(sketch.to.count): sai a última dela, \(out).")) + twice
        case .kept:
            return sketch.job == .squeeze && sketch.from.contains(sketch.input[at]) ? lang.t("The first \(letter) of the run goes through.", "O primeiro \(letter) da sequência passa.") : lang.t("\(letter) isn't in the list: it goes through as it came.", "\(letter) não está na lista: passa como entrou.")
        case .squeezed: return lang.t("Another \(letter) right after a \(letter): `-s` keeps only one.", "Outro \(letter) logo depois de um \(letter): o `-s` deixa um só.")
        case .deleted: return lang.t("\(letter) is in the list: `-d` deletes it.", "\(letter) está na lista: o `-d` apaga.")
        }
    }

    private var summary: String {
        let change = lang.t("`\(String(sketch.input))` became `\(String(sketch.output))`. ", "`\(String(sketch.input))` virou `\(String(sketch.output))`. ")
        guard !sketch.input.isEmpty else { return lang.t("Nothing came in, and nothing comes out.", "Não entrou nada, e não sai nada.") }
        switch sketch.job {
        case .replace: return change + lang.t("Each letter was swapped on its own: `tr` never saw a word.", "Cada letra foi trocada sozinha: o `tr` não viu palavra nenhuma.")
        case .squeeze: return change + lang.t("Only repeats that touch each other are merged.", "Só as repetições vizinhas se juntam.")
        case .delete: return change + lang.t("Every letter of the list is gone.", "Todas as letras da lista sumiram.")
        }
    }
}

// MARK: Middle lines

/// The lines that go through each half of the two ways of taking from line A to B. The test runs both.
nonisolated struct LineCut: Sendable {
    let count: Int
    let first: Int
    let last: Int

    var length: Int { last - first + 1 }
    var wanted: [Int] { Array(1...count).filter { (first...last).contains($0) } }

    /// `tail -n +A`, then `head -n N`.
    var fromStart: [Int] { Array(1...count).filter { $0 >= first } }
    var tailHead: [Int] { Array(fromStart.prefix(length)) }

    /// `head -n B`, then `tail -n N`.
    var toEnd: [Int] { Array(Array(1...count).prefix(last)) }
    var headTail: [Int] { Array(toEnd.suffix(length)) }
}

private struct LineRangeFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var first = 5
    @State private var last = 15
    private static let count = 12

    var body: some View {
        let cut = LineCut(count: Self.count, first: first, last: last)
        VStack(spacing: 14) {
            FlowLayout(spacing: 18) {
                slider("A", $first, 1...Self.count) { if last < first { last = first } }
                slider("B", $last, 1...Self.count + 4) { if first > last { first = last } }
            }
            MeasuredWidth { width in board(cut, min(width, 620 * scale.figureScale)) }
            FigureNote(note(cut), color: cut.headTail == cut.tailHead ? Theme.secondary : Theme.fail, reserving: [String(repeating: "a", count: 175)], lines: .center)
                .frame(maxWidth: 560)
        }
    }

    private func slider(_ name: String, _ value: Binding<Int>, _ range: ClosedRange<Int>, _ fix: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            ToolText("\(name) = \(value.wrappedValue)", ToolInk.now, size: 13, weight: .semibold).frame(width: 58 * scale.figureScale, alignment: .leading)
            Slider(value: Binding { Double(value.wrappedValue) } set: { value.wrappedValue = Int($0.rounded()); fix() }, in: Double(range.lowerBound)...Double(range.upperBound), step: 1)
                .labelsHidden()
                .figureControls()
                .frame(width: 170)
                .accessibilityLabel(name == "A" ? lang.t("First line", "Primeira linha") : lang.t("Last line", "Última linha"))
                .accessibilityValue("\(value.wrappedValue)")
        }
    }

    private func board(_ cut: LineCut, _ width: CGFloat) -> some View {
        HStack(alignment: .top, spacing: 14) {
            form(cut, "tail -n +\(cut.first)", cut.fromStart, "head -n \(cut.length)", cut.tailHead)
            form(cut, "head -n \(cut.last)", cut.toEnd, "tail -n \(cut.length)", cut.headTail)
        }
        .frame(width: width)
    }

    /// The three columns of one way: the file, what goes through the first command and what goes
    /// through the second.
    private func form(_ cut: LineCut, _ one: String, _ middle: [Int], _ two: String, _ out: [Int]) -> some View {
        let isRight = out == cut.wanted
        return VStack(spacing: 8) {
            VStack(spacing: 1) {
                ToolText(one, ToolInk.program, size: 12, weight: .semibold)
                ToolText("| " + two, ToolInk.program, size: 12, weight: .semibold)
            }
            HStack(alignment: .top, spacing: 5) {
                column(cut, Set(1...cut.count))
                column(cut, Set(middle))
                column(cut, Set(out), isLast: true)
            }
            ToolLabel(isRight ? "\(lang.many(out.count, "line", "lines", "linha", "linhas")), " + lang.noun(out.count, "the right one", "the right ones", "a certa", "as certas") : lang.t("\(lang.many(out.count, "line", "lines", "linha", "linhas")), \(out.count - cut.wanted.count) too many", "\(lang.many(out.count, "line", "lines", "linha", "linhas")), \(out.count - cut.wanted.count) a mais"), isRight ? Theme.pass : Theme.fail, strong: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(one) | \(two): " + out.map(String.init).joined(separator: " "))
    }

    private func column(_ cut: LineCut, _ lines: Set<Int>, isLast: Bool = false) -> some View {
        VStack(spacing: 2) {
            ForEach(1...cut.count, id: \.self) { line in
                let isIn = lines.contains(line), isWanted = (cut.first...cut.last).contains(line)
                let tint = isLast ? (isWanted ? ToolInk.goesOut : ToolInk.lost) : isWanted ? ToolInk.now : Theme.secondary
                ToolText("\(line)", isIn ? Theme.text : Theme.tertiary, size: 10.5, weight: isIn && isWanted ? .semibold : .regular)
                    .frame(maxWidth: .infinity)
                    .frame(height: 15 * scale.figureScale)
                    .background(tint.opacity(isIn ? 0.24 : 0), in: RoundedRectangle(cornerRadius: 3, style: .continuous))
                    .opacity(isIn ? 1 : 0.35)
            }
        }
    }

    private func note(_ cut: LineCut) -> String {
        if cut.headTail != cut.tailHead {
            let extra = cut.headTail.count - cut.wanted.count
            return lang.t("The file ends at line \(cut.count), before B. `head -n \(cut.last)` lets everything through, and `tail -n \(cut.length)` counts \(cut.length) from the real end: \(extra) \(extra == 1 ? "line" : "lines") from before A \(extra == 1 ? "comes" : "come") along.", "O arquivo acaba na linha \(cut.count), antes de B. O `head -n \(cut.last)` deixa passar tudo, e o `tail -n \(cut.length)` conta \(cut.length) a partir do fim de verdade: \(extra == 1 ? "vem 1 linha" : "vêm \(extra) linhas") de antes de A.")
        }
        if cut.last > cut.count { return lang.t("B is past the end, but the two forms still agree, because A is line 1.", "B passa do fim, mas as duas formas ainda concordam, porque A é a linha 1.") }
        return lang.t("From \(cut.first) to \(cut.last) there are \(cut.last) - \(cut.first) + 1 = \(lang.many(cut.length, "line", "lines", "linha", "linhas")): the subtraction leaves one of the ends out, and the + 1 brings it back.", "De \(cut.first) a \(cut.last) são \(cut.last) - \(cut.first) + 1 = \(lang.many(cut.length, "line", "lines", "linha", "linhas")): a subtração deixa uma das pontas de fora, e o + 1 a traz de volta.")
    }
}
