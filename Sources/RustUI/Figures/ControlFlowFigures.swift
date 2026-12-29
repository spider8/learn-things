import CodeUI
import LearnCore
import LearnUI
import SwiftUI

/// As figuras de "Controle de fluxo".
enum ControlFlowFigures: String, FigureGroup {
    case ranges = "range-stepper"
    case labels = "labelled-break"

    var body: some View {
        switch self {
        case .ranges: RangeFigure()
        case .labels: LabelFigure()
        }
    }
}

// MARK: - Intervalos

/// Os intervalos da figura e o que o corpo do laço recebe de cada um. O teste compara com o rustc.
nonisolated enum RangeChoice: String, CaseIterable {
    case open = "1..4"
    case closed = "1..=4"
    case reversed = "(1..=4).rev()"
    case backwards = "5..=1"
    case stepped = "(1..10).step_by(4)"

    var items: [Int] {
        switch self {
        case .open: [1, 2, 3]
        case .closed: [1, 2, 3, 4]
        case .reversed: [4, 3, 2, 1]
        case .backwards: []
        case .stepped: [1, 5, 9]
        }
    }

    /// Onde o intervalo começa e acaba na reta, e se o fim entra.
    var bounds: (start: Int, end: Int, includesEnd: Bool) {
        switch self {
        case .open: (1, 4, false)
        case .closed, .reversed: (1, 4, true)
        case .backwards: (5, 1, true)
        case .stepped: (1, 10, false)
        }
    }
}

private struct RangeFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var choice = RangeChoice.open

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Range", "Intervalo"), selection: $choice, options: RangeChoice.allCases.map { ($0, $0.rawValue) })
            CodeLabel("for i in \(choice.rawValue) { … }", size: 14)
            SameHeight(choice, among: RangeChoice.allCases) { RangeWalk(choice: $0) }
        }
    }
}

private struct RangeWalk: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let choice: RangeChoice

    var body: some View {
        FigureSteps(notes: notes) { step in
            VStack(spacing: 14) {
                WithWidth { line(min($0, 600 * scale.figureScale), step: step) }
                received(Array(choice.items.prefix(step)))
            }
        }
    }

    /// Um passo antes do laço, um por volta e um no fim.
    private var notes: [String] {
        let items = choice.items, bounds = choice.bounds
        let before = switch choice {
        case .open: lang.t("The open circle on 4 says it all: the end stays out.", "A bolinha aberta no 4 diz tudo: o fim fica de fora.")
        case .closed: lang.t("With `=`, the circle on 4 is filled: the end is in.", "Com o `=`, a bolinha do 4 é cheia: o fim entra.")
        case .reversed: lang.t("The same range as `1..=4`, handed out from the other end.", "O mesmo intervalo de `1..=4`, entregue a partir da outra ponta.")
        case .backwards: lang.t("The start is already past the end. A range only walks to the right.", "O começo já passou do fim. Um intervalo só anda para a direita.")
        case .stepped: lang.t("One number, and then it skips to the fourth one after it.", "Um número, e depois um pulo até o quarto seguinte.")
        }
        guard !items.isEmpty else {
            return [before, lang.t("The body did not run even once. No error and no warning: an empty range is a valid range.", "O corpo não rodou nenhuma vez. Sem erro e sem aviso: um intervalo vazio é um intervalo válido.")]
        }
        let turns = items.enumerated().map { lang.t("Turn \($0.offset + 1): `i` is \($0.element).", "Volta \($0.offset + 1): `i` vale \($0.element).") }
        let end = switch choice {
        case .open: lang.t("Next would be 4, which is out. The loop is over after \(items.count) turns: `end − start`.", "O próximo seria o 4, que está fora. O laço acabou depois de \(items.count) voltas: `fim − começo`.")
        case .stepped: lang.t("9 + 4 is past \(bounds.end). The loop is over.", "9 + 4 passa de \(bounds.end). O laço acabou.")
        default: lang.t("There are no more numbers. The loop is over after \(items.count) turns.", "Não há mais números. O laço acabou depois de \(items.count) voltas.")
        }
        return [before] + turns + [end]
    }

    private func line(_ width: CGFloat, step: Int) -> some View {
        let s = scale.figureScale, bounds = choice.bounds, items = choice.items
        let margin = 18 * s, unit = (width - margin * 2) / 10, y = 44 * s
        func x(_ value: Int) -> CGFloat { margin + CGFloat(value) * unit }
        let done = Set(items.prefix(step))
        let now = step == 0 ? nil : items.indices.contains(step - 1) ? items[step - 1] : nil
        let empty = bounds.start > bounds.end
        return PinBoard(width, 82 * s) {
            Capsule().fill(Theme.progressTrack).pin(CGRect(x: x(0), y: y - 1.5, width: unit * 10, height: 3))
            if !empty {
                Capsule().fill(RustInk.data.opacity(0.45)).pin(CGRect(x: x(bounds.start), y: y - 3, width: CGFloat(bounds.end - bounds.start) * unit, height: 6))
            }
            ForEach(0..<11, id: \.self) { value in
                let lit = done.contains(value)
                CodeLabel("\(value)", color: lit ? RustInk.data : Theme.secondary, size: 12, strong: lit).pin(x(value), y + 14 * s, .top)
                Circle().fill(lit ? RustInk.data : Theme.tertiary).pin(CGRect(x: x(value) - 3, y: y - 3, width: 6, height: 6))
            }
            end(at: x(bounds.start), y, filled: true, tint: empty ? Theme.fail : RustInk.data)
            end(at: x(bounds.end), y, filled: bounds.includesEnd, tint: empty ? Theme.fail : RustInk.data)
            if empty {
                SmallLabel(lang.t("start", "começo"), color: Theme.fail).pin(x(bounds.start), y - 14 * s, .bottom)
                SmallLabel(lang.t("end", "fim"), color: Theme.fail).pin(x(bounds.end), y - 14 * s, .bottom)
            }
            CodeLabel("i", color: Theme.text, size: 12, strong: true)
                .frame(width: 22 * s, height: 22 * s)
                .background(RustInk.second.opacity(0.35), in: .circle)
                .overlay(Circle().strokeBorder(RustInk.second))
                .opacity(now == nil ? 0 : 1)
                .pin(x(now ?? items.last ?? bounds.start), y - 12 * s, .bottom)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(now.map { lang.t("The cursor is on \($0)", "O cursor está no \($0)") } ?? "for i in \(choice.rawValue)")
    }

    private func end(at x: CGFloat, _ y: CGFloat, filled: Bool, tint: Color) -> some View {
        Circle().fill(filled ? tint : Theme.panel).overlay(Circle().strokeBorder(tint, lineWidth: 2)).pin(CGRect(x: x - 7, y: y - 7, width: 14, height: 14))
    }

    private func received(_ items: [Int]) -> some View {
        HStack(spacing: 8) {
            SmallLabel(lang.t("the body got", "o corpo recebeu"))
            HStack(spacing: 5) {
                ForEach(items, id: \.self) { item in
                    CodeLabel("\(item)", size: 14, strong: true)
                        .frame(width: 30 * scale.figureScale, height: 28 * scale.figureScale)
                        .inkBox(RustInk.data)
                        .transition(.scale(scale: 0.5).combined(with: .opacity))
                }
                if items.isEmpty { SmallLabel(lang.t("nothing", "nada"), color: Theme.tertiary) }
            }
            .frame(height: 30 * scale.figureScale)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - break com rótulo

/// O programa da figura e as voltas que ele dá, tiradas do mesmo laço em Swift. O teste conta as do rustc.
nonisolated enum LabelSteps {
    struct Turn: Equatable {
        let row: Int, column: Int
        var found: Bool { row * column == 4 }
    }

    static func program(labelled: Bool, _ lang: AppLanguage) -> String {
        let rows = lang.t("rows", "linhas"), row = lang.t("row", "linha"), column = lang.t("column", "coluna")
        return """
        '\(rows): for \(row) in 1..=3 {
            for \(column) in 1..=3 {
                if \(row) * \(column) == 4 {
                    break\(labelled ? " '\(rows)" : "");
                }
            }
        }
        """
    }

    static func turns(labelled: Bool) -> [Turn] {
        var turns: [Turn] = []
        rows: for row in 1...3 {
            for column in 1...3 {
                turns.append(Turn(row: row, column: column))
                if row * column == 4 {
                    if labelled { break rows }
                    break
                }
            }
        }
        return turns
    }
}

private struct LabelFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var labelled = true

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: "break", selection: $labelled, options: [(true, lang.t("break 'rows", "break 'linhas")), (false, "break")])
            SameHeight(labelled, among: [true, false]) { labelled in
                let turns = LabelSteps.turns(labelled: labelled)
                FigureSteps(notes: turns.indices.map { note(turns, $0, labelled) }, pace: .milliseconds(900)) { step in
                    CodeStage(LabelSteps.program(labelled: labelled, lang), line: turns[step].found ? 4 : 3) {
                        VStack(spacing: 10) {
                            grid(turns, step: step)
                            ValueChip(name: lang.t("times the body ran", "voltas do corpo"), value: "\(step + 1)", tint: RustInk.data)
                        }
                    }
                }
            }
        }
    }

    private func note(_ turns: [LabelSteps.Turn], _ step: Int, _ labelled: Bool) -> String {
        let turn = turns[step]
        let place = lang.t("row \(turn.row), column \(turn.column)", "linha \(turn.row), coluna \(turn.column)")
        if turn.found {
            return labelled
                ? lang.t("\(turn.row) × \(turn.column) = 4. The label names the outer loop, and `break` leaves both: row 3 never starts.",
                         "\(turn.row) × \(turn.column) = 4. O rótulo é do laço de fora, e o `break` sai dos dois: a linha 3 nem começa.")
                : lang.t("\(turn.row) × \(turn.column) = 4. Without the label, `break` leaves only the inner loop: column 3 is skipped and row 3 goes on.",
                         "\(turn.row) × \(turn.column) = 4. Sem o rótulo, o `break` sai só do laço de dentro: a coluna 3 é pulada e a linha 3 segue.")
        }
        if step == turns.count - 1 {
            return lang.t("\(place): the end of the range. The search went on after it had found what it wanted.",
                          "\(place): o fim do intervalo. A busca seguiu depois de já ter achado o que queria.")
        }
        return lang.t("\(place): \(turn.row) × \(turn.column) = \(turn.row * turn.column), not 4.", "\(place): \(turn.row) × \(turn.column) = \(turn.row * turn.column), não é 4.")
    }

    private func grid(_ turns: [LabelSteps.Turn], step: Int) -> some View {
        let s = scale.figureScale, side = 44 * s
        let visited = turns.prefix(step + 1)
        return Grid(horizontalSpacing: 5, verticalSpacing: 5) {
            GridRow {
                Color.clear.frame(width: 1, height: 1)
                ForEach(1...3, id: \.self) { SmallLabel("\($0)") }
            }
            ForEach(1...3, id: \.self) { row in
                GridRow {
                    SmallLabel("\(row)")
                    ForEach(1...3, id: \.self) { column in
                        let turn = LabelSteps.Turn(row: row, column: column)
                        let seen = visited.contains(turn)
                        // Uma casa que nenhuma volta vai visitar mais: ficou para trás ou o laço acabou.
                        let skipped = !seen && !turns.contains(turn) && visited.contains(where: \.found)
                        ZStack {
                            if skipped { Hatching().stroke(Theme.tertiary.opacity(0.5), lineWidth: 1) }
                            CodeLabel("\(row * column)", color: seen ? Theme.text : Theme.tertiary, size: 14, strong: turn == turns[step])
                        }
                        .frame(width: side, height: side * 0.8)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
                        .inkBox(seen ? (turn.found ? Theme.pass : RustInk.data) : Theme.tertiary, lit: turn == turns[step] || (seen && turn.found), dashed: skipped)
                    }
                }
            }
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("\(visited.count) of 9 cells visited", "\(visited.count) de 9 casas visitadas"))
    }
}
