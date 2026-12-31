import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Chapter 6: aggregation.
enum C06AggregateFigures: String, FigureGroup {
    case state = "aggregate-state"
    case margins = "rollup-margins"
    case percentile = "percentile-position"
    case hashOrSorted = "hash-vs-sorted-aggregate"

    var body: some View {
        switch self {
        case .state: AggregateStateFigure()
        case .margins: RollupMarginsFigure()
        case .percentile: PercentileFigure()
        case .hashOrSorted: HashOrSortedFigure()
        }
    }
}

/// Six aggregates over the same column: each one's box after each row.
private struct AggregateStateFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var input = AggregateSketch.Input.all

    var body: some View {
        let sketch = AggregateSketch(input), last = sketch.rows.count + 1
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Rows", "Linhas"), selection: $input, options: [
                (.all, lang.t("four rows", "quatro linhas")), (.none, lang.t("no rows", "nenhuma linha")), (.filtered, "FILTER (WHERE x > 3)"),
            ])
            FigureSteps(notes: (0...last).map { note(sketch, $0) }, pace: .milliseconds(2200)) { step in
                VStack(spacing: 14) {
                    column(sketch, step)
                    TileGrid(minimum: 160) {
                        ForEach(AggregateSketch.Function.allCases, id: \.self) { box(sketch, $0, step: step, last: last) }
                    }
                }
            }
            .id(input)
        }
    }

    /// Column `x`, laid flat, with the current row highlighted.
    private func column(_ sketch: AggregateSketch, _ step: Int) -> some View {
        HStack(spacing: 6) {
            FigureTitle("x", color: RowInk.left, mono: true)
            ForEach(AggregateSketch.values.indices, id: \.self) { i in
                let value = AggregateSketch.values[i], out = sketch.input == .none || step > i && !sketch.enters(value)
                ValueBox(text: value.map(String.init) ?? "NULL", tint: value == nil ? nil : RowInk.left, look: out ? .gone : step == i + 1 ? .lit : step > i + 1 ? .faded : .idle, width: 52)
            }
        }
        .fixedSize()
    }

    private func box(_ sketch: AggregateSketch, _ function: AggregateSketch.Function, step: Int, last: Int) -> some View {
        let final = step == last, row = step > 0 && !final ? sketch.rows[step - 1] : nil
        let arriving = step > 0 && !final && sketch.enters(row), effect = arriving ? sketch.effect(function, row) : nil
        let value = final ? sketch.result(function) : sketch.state(function, after: step)
        return FigureTile(tint: final ? RowInk.kept : effect == .changed ? RowInk.work : nil) {
            VStack(alignment: .leading, spacing: 4) {
                FigureTitle(function.rawValue, color: final ? RowInk.kept : RowInk.work, mono: true)
                Text(value)
                    .font(Theme.scaled(16, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
                    .foregroundStyle(value == "NULL" ? RowInk.null : Theme.text)
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                FigureNote(caption(sketch, function, step: step, effect: effect, final: final))
            }
        }
        .opacity(effect == .skipped || step > 0 && !final && !arriving ? 0.55 : 1)
        .accessibilityElement(children: .combine)
    }

    private func caption(_ sketch: AggregateSketch, _ function: AggregateSketch.Function, step: Int, effect: AggregateSketch.Effect?, final: Bool) -> String {
        if final, function == .avg, sketch.input == .none { return lang.t("count 0: gives NULL", "contagem 0: dá NULL") }
        if final { return function == .avg ? lang.t("sum / count", "soma / contagem") : lang.t("the state itself", "o próprio estado") }
        if step == 0 { return lang.t("initial state", "estado inicial") }
        return switch effect {
        case .changed: lang.t("changed", "mudou")
        case .called: lang.t("called, added nothing", "chamada, não somou")
        case .skipped: lang.t("not even called", "nem foi chamada")
        case nil: lang.t("the row did not arrive", "a linha não chegou")
        }
    }

    private func note(_ sketch: AggregateSketch, _ step: Int) -> String {
        if step == 0 { return lang.t("Before any row, each aggregate has a box with its **initial state**. `avg` keeps two numbers: the count and the sum.", "Antes de qualquer linha, cada agregado tem uma caixa com o **estado inicial**. O `avg` guarda dois números: a contagem e a soma.") }
        if step == sketch.rows.count + 1 {
            return sketch.input == .none
                ? lang.t("No row arrived, and no box changed: **0 for `count`, `NULL` for the others**. In `avg`, the final function finds a count of 0 and returns `NULL` instead of dividing by zero.", "Nenhuma linha chegou, e nenhuma caixa mudou: **0 no `count`, `NULL` nos outros**. No `avg`, a função final vê a contagem em 0 e devolve `NULL`, em vez de dividir por zero.")
                : lang.t("The final function turns the state into the result. Only `avg` has something to compute; the others return what is in the box.", "A função final transforma o estado em resultado. Só o `avg` tem uma conta a fazer; os outros devolvem o que está na caixa.")
        }
        let value = sketch.rows[step - 1]
        if !sketch.enters(value) {
            return value == nil
                ? lang.t("`NULL > 3` is not true: `FILTER` stops the row **before every box**, `count(*)` included.", "`NULL > 3` não é verdadeiro: o `FILTER` para a linha **antes de todas as caixas**, até a do `count(*)`.")
                : lang.t("3 is not greater than 3: `FILTER` stops the row before the boxes.", "3 não é maior que 3: o `FILTER` para a linha antes das caixas.")
        }
        return value.map { lang.t("\($0) arrives. Each box computes its new state from the old one and the value; the row is not kept.", "Chega o \($0). Cada caixa calcula o estado novo a partir do antigo e do valor; a linha não fica guardada.") }
            ?? lang.t("A `NULL` arrives. `count(*)` counts the row and `array_agg` keeps the `NULL`. **The other four stay as they were.**", "Chega um `NULL`. O `count(*)` conta a linha, e o `array_agg` guarda o `NULL`. **As outras quatro ficam como estavam.**")
    }
}

/// A spreadsheet with margins. Each way of grouping highlights the cells and margins it computes.
private struct RollupMarginsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var form = RollupSketch.Form.rollup
    @State private var picked = Cell(month: 0, method: nil)

    private struct Cell: Hashable { let month: Int?, method: Int? }

    var body: some View {
        let sketch = RollupSketch(form)
        VStack(spacing: 14) {
            FigureMenu("GROUP BY", selection: $form.animation(.smooth(duration: 0.35)), options: RollupSketch.Form.allCases.map { ($0, $0.rawValue) })
                .frame(maxWidth: .infinity, alignment: .leading)
            Grid(horizontalSpacing: 5, verticalSpacing: 5) {
                GridRow {
                    Color.clear.frame(width: 1, height: 1)
                    ForEach(RollupSketch.methods, id: \.self) { FigureTitle($0, color: RowInk.right, mono: true) }
                    FigureNote(lang.t("month total", "total do mês"))
                }
                ForEach(RollupSketch.months.indices, id: \.self) { line($0, sketch) }
                line(nil, sketch)
            }
            .frame(maxWidth: 520 * scale.figureScale)
            VStack(alignment: .leading, spacing: 6) {
                FigureNote(lang.t("Each set, its `GROUPING(month, method)` and how many rows it gives", "Cada conjunto, o `GROUPING(month, method)` dele e quantas linhas ele dá"))
                FlowLayout(spacing: 6) {
                    ForEach(RollupSketch.Level.allCases, id: \.self) { level in
                        let on = sketch.levels.contains(level)
                        RowChip(text: "\(set(level)) · \(level.rawValue) · \(lang.many(RollupSketch.rows(level), "row", "rows", "linha", "linhas"))", tint: tint(level), look: on ? .lit : .faded)
                    }
                }
            }
            .frame(maxWidth: 520 * scale.figureScale)
            row(sketch)
            FigureNote(note(sketch), reserving: notes, lines: .center).frame(maxWidth: 560)
        }
    }

    private func line(_ month: Int?, _ sketch: RollupSketch) -> some View {
        GridRow {
            Group {
                if let month { FigureTitle(String(RollupSketch.months[month].prefix(7)), color: RowInk.key, mono: true) } else { FigureNote(lang.t("method total", "total do método")) }
            }
            .gridColumnAlignment(.leading)
            ForEach(RollupSketch.methods.indices, id: \.self) { cell(Cell(month: month, method: $0), sketch) }
            cell(Cell(month: month, method: nil), sketch)
        }
    }

    private func cell(_ cell: Cell, _ sketch: RollupSketch) -> some View {
        let level = RollupSketch.level(month: cell.month, method: cell.method), on = sketch.levels.contains(level), now = picked == cell
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return Button { picked = cell } label: {
            Text(lang.decimal(Double(RollupSketch.amount(month: cell.month, method: cell.method)) / 100, digits: 0))
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: level == .cell ? .regular : .semibold).monospacedDigit())
                .foregroundStyle(on ? Theme.text : Theme.secondary)
                .opacity(on ? 1 : 0.5)
                .lineLimit(1)
                .fixedSize()
                .frame(maxWidth: .infinity)
                .frame(height: 30 * scale.figureScale)
                .background(tint(level).opacity(on ? 0.2 : 0), in: shape)
                .overlay(shape.strokeBorder(now ? Theme.text : on ? tint(level).opacity(0.6) : Theme.hairline, style: StrokeStyle(lineWidth: now ? 2 : 1, dash: on ? [] : [3, 3])))
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityValue(on ? lang.t("computed", "calculada") : lang.t("not computed", "não calculada"))
    }

    private func set(_ level: RollupSketch.Level) -> String {
        switch level {
        case .cell: "(month, method)"
        case .month: "(month)"
        case .method: "(method)"
        case .total: "()"
        }
    }

    private func tint(_ level: RollupSketch.Level) -> Color {
        switch level {
        case .cell: RowInk.left
        case .month: RowInk.key
        case .method: RowInk.right
        case .total: RowInk.work
        }
    }

    /// The result row that comes out of the chosen cell.
    private func row(_ sketch: RollupSketch) -> some View {
        let level = RollupSketch.level(month: picked.month, method: picked.method), on = sketch.levels.contains(level)
        let amount = RollupSketch.amount(month: picked.month, method: picked.method)
        let texts = [picked.month.map { RollupSketch.months[$0] } ?? "NULL", picked.method.map { RollupSketch.methods[$0] } ?? "NULL", "\(amount / 100).\(String(amount % 100 + 100).suffix(2))", "\(level.rawValue)"]
        let tints: [Color?] = [picked.month == nil ? nil : RowInk.key, picked.method == nil ? nil : RowInk.right, tint(level), tint(level)]
        return Grid(horizontalSpacing: 5, verticalSpacing: 4) {
            GridRow { ForEach(["month", "method", "revenue", "GROUPING"], id: \.self) { FigureTitle($0, color: Theme.secondary, mono: true) } }
            GridRow {
                ForEach(0..<4, id: \.self) { i in
                    ValueBox(text: texts[i], tint: tints[i], look: on ? .idle : .gone, width: [88, 64, 82, 70][i], height: 28, size: 12.5)
                }
            }
        }
        .fixedSize()
        .accessibilityElement(children: .combine)
    }

    private var notes: [String] {
        [note(RollupSketch(.plain), Cell(month: 0, method: nil)), note(RollupSketch(.rollup), Cell(month: 0, method: nil)), note(RollupSketch(.reversed), Cell(month: nil, method: 0)), note(RollupSketch(.cube), Cell(month: nil, method: nil))]
    }

    private func note(_ sketch: RollupSketch, _ cell: Cell? = nil) -> String {
        let cell = cell ?? picked, level = RollupSketch.level(month: cell.month, method: cell.method)
        let sizes = sketch.levels.map { "\(RollupSketch.rows($0))" }.joined(separator: " + ")
        let total = sketch.levels.count == 1 ? lang.t("**\(sketch.rows) rows**, no margin.", "**\(sketch.rows) linhas**, sem margem nenhuma.") : lang.t("\(sizes) = **\(sketch.rows) rows**.", "\(sizes) = **\(sketch.rows) linhas**.")
        guard sketch.levels.contains(level) else {
            return total + lang.t(" The set \(set(level)) is not in this query, and the chosen row does not come out.", " O conjunto \(set(level)) não está nesta consulta, e a linha escolhida não sai.")
        }
        switch level {
        case .cell: return total + lang.t(" The chosen row has both values, and `GROUPING` gives 0. Pick a cell on a margin.", " A linha escolhida tem os dois valores, e o `GROUPING` dá 0. Escolha uma célula da margem.")
        case .month: return total + lang.t(" In the chosen row, the `NULL` in `method` means **all methods**.", " Na linha escolhida, o `NULL` em `method` quer dizer **todos os métodos**.")
        case .method: return total + lang.t(" In the chosen row, the `NULL` in `month` means **all months**.", " Na linha escolhida, o `NULL` em `month` quer dizer **todos os meses**.")
        case .total: return total + lang.t(" In the chosen row, both `NULL`s mean **all of them**: it is the grand total.", " Na linha escolhida, os dois `NULL` querem dizer **todos**: é o total geral.")
        }
    }
}

/// A department's salaries in order, and the point each percentile picks.
private struct PercentileFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var fraction = 50.0

    var body: some View {
        let sketch = PercentileSketch(hundredths: Int(fraction.rounded()))
        VStack(spacing: 14) {
            HStack(spacing: 10) {
                FigureTitle("p = \(sketch.hundredths == 100 ? "1" : "0").\(String(sketch.hundredths % 100 + 100).suffix(2))", color: RowInk.work, mono: true).fixedSize()
                Slider(value: $fraction, in: 0...100, step: 5) { Text(lang.t("Fraction", "Fração")) }
                    .labelsHidden()
                    .figureControls()
                    .frame(maxWidth: 320)
                    .accessibilityValue(p(sketch))
            }
            chart(sketch)
            // With large text the three don't fit side by side, and the function name broke at the
            // last letter.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 10) { percentiles(sketch); mean }
                VStack(spacing: 10) {
                    HStack(alignment: .top, spacing: 10) { percentiles(sketch) }
                    mean
                }
            }
            FigureNote(note(sketch), reserving: (0...20).map { note(PercentileSketch(hundredths: $0 * 5)) }, lines: .center).frame(maxWidth: 560)
        }
    }

    @ViewBuilder private func percentiles(_ sketch: PercentileSketch) -> some View {
        ScoreTile(money(sketch.continuous), "percentile_cont", tint: RowInk.work)
        ScoreTile(money(Double(sketch.discrete)), "percentile_disc", tint: RowInk.kept)
    }

    private var mean: some View {
        ScoreTile(money(PercentileSketch.mean), lang.t("mean (avg)", "média (avg)"), tint: RowInk.key)
    }

    private func p(_ sketch: PercentileSketch) -> String { lang.decimal(Double(sketch.hundredths) / 100, digits: 2) }
    private func money(_ value: Double) -> String { lang.decimal(value, digits: 0) }

    private func chart(_ sketch: PercentileSketch) -> some View {
        let s = scale.figureScale, height = 150 * s, foot = 22 * s, most = 33_000.0
        return GeometryReader { box in
            let step = box.size.width / CGFloat(PercentileSketch.salaries.count)
            let x = { (position: Double) in (CGFloat(position) + 0.5) * step }
            let y = { (value: Double) in height - CGFloat(value / most) * (height - 16 * s) }
            ZStack(alignment: .topLeading) {
                ForEach(PercentileSketch.salaries.indices, id: \.self) { i in
                    let value = Double(PercentileSketch.salaries[i]), chosen = i == sketch.discreteIndex
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(chosen ? RowInk.kept.opacity(0.75) : RowInk.left.opacity(0.28))
                        .frame(width: step * 0.62, height: height - y(value))
                        .position(x: x(Double(i)), y: (height + y(value)) / 2)
                    Text(money(value))
                        .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, weight: chosen ? .bold : .regular).monospacedDigit())
                        .foregroundStyle(chosen ? RowInk.kept : Theme.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .frame(width: step - 3)
                        .position(x: x(Double(i)), y: height + foot / 2)
                }
                // The line joining the tops of the two neighbors is where `cont` walks.
                Path { path in
                    path.move(to: CGPoint(x: x(0), y: y(Double(PercentileSketch.salaries[0]))))
                    for i in 1..<PercentileSketch.salaries.count { path.addLine(to: CGPoint(x: x(Double(i)), y: y(Double(PercentileSketch.salaries[i])))) }
                }
                .stroke(RowInk.work.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
                Segment(from: CGPoint(x: 0, y: y(PercentileSketch.mean)), to: CGPoint(x: box.size.width, y: y(PercentileSketch.mean)))
                    .stroke(RowInk.key, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                Circle().fill(RowInk.work)
                    .overlay(Circle().strokeBorder(Theme.text, lineWidth: 1.5))
                    .frame(width: 13 * s, height: 13 * s)
                    .position(x: x(sketch.position), y: y(sketch.continuous))
            }
        }
        .frame(height: height + foot)
        .frame(maxWidth: 480 * s)
        .animation(.smooth(duration: 0.25), value: sketch.hundredths)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Eight salaries in order: ", "Oito salários em ordem: ") + PercentileSketch.salaries.map { money(Double($0)) }.joined(separator: ", "))
    }

    private func note(_ sketch: PercentileSketch) -> String {
        let position = lang.decimal(sketch.position, digits: 2), low = Int(sketch.position)
        let place = sketch.position == Double(low)
            ? lang.t("Position \(p(sketch)) × 7 = \(position) falls right on a salary, and `cont` returns it.", "A posição \(p(sketch)) × 7 = \(position) cai em cima de um salário, e o `cont` o devolve.")
            : PercentileSketch.salaries[low] == PercentileSketch.salaries[low + 1]
                ? lang.t("Position \(p(sketch)) × 7 = \(position) falls between two equal salaries.", "A posição \(p(sketch)) × 7 = \(position) cai entre dois salários iguais.")
                : lang.t("Position \(p(sketch)) × 7 = \(position) falls between two salaries, and `cont` returns a value in between that **nobody earns**.", "A posição \(p(sketch)) × 7 = \(position) cai entre dois salários, e o `cont` devolve um valor do meio do caminho, que **ninguém ganha**.")
        let count = sketch.discreteIndex + 1
        return place + lang.t(" `disc` takes the first salary by which \(p(sketch)) of the rows have gone by: the \(count)\(ordinal(count)) of 8.", " O `disc` pega o primeiro salário em que já passou \(p(sketch)) das linhas: o \(count)º de 8.")
    }

    private func ordinal(_ n: Int) -> String { n == 1 ? "st" : n == 2 ? "nd" : n == 3 ? "rd" : "th" }
}

/// The same rows in a `HashAggregate` and in a `GroupAggregate`: how many boxes stay open.
struct HashOrSortedFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var sorted = false
    @State private var tight = false

    var body: some View {
        let sketch = GroupingSketch(sorted: sorted, limit: tight ? 2 : 3), moments = sketch.moments
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Strategy", "Estratégia"), selection: $sorted, options: [(false, "HashAggregate"), (true, "GroupAggregate")])
            FigureCheck(lang.t("memory for only two boxes", "memória para duas caixas só"), isOn: $tight)
            FigureSteps(notes: moments.map { note(sketch, $0) }, pace: .milliseconds(1700)) { step in
                let now = moments[step]
                VStack(spacing: 14) {
                    FlowLayout(spacing: 5) {
                        ForEach(sketch.input) { row in
                            let passed = now.secondPass || now.row == nil || row.id == now.row?.id || position(row, sketch) < position(now.row!, sketch)
                            RowChip(text: "\(row.key) \(row.value)", tint: tint(row.key), look: row.id == now.row?.id ? .lit : passed ? .faded : .idle)
                        }
                    }
                    .frame(maxWidth: 420 * scale.figureScale)
                    .fixedSize(horizontal: false, vertical: true)
                    HStack(alignment: .top, spacing: 8) {
                        ForEach(0..<(sorted ? 1 : sketch.limit), id: \.self) { i in slot(i < now.boxes.count ? now.boxes[i] : nil, lit: i < now.boxes.count && now.boxes[i].key == now.row?.key) }
                    }
                    SideBySide(minimum: 460, spacing: 10) {
                        if tight && !sorted {
                            ChipBox(title: lang.t("on disk", "no disco"), detail: lang.t("rows waiting", "linhas que esperam"), tint: RowInk.dropped) {
                                ForEach(now.waiting) { RowChip(text: "\($0.key) \($0.value)", tint: tint($0.key)) }
                            } most: { ForEach(GroupingSketch.file.filter { $0.key == "boleto" }) { RowChip(text: "\($0.key) \($0.value)", tint: tint($0.key)) } }
                        }
                        ChipBox(title: lang.t("result", "resultado"), detail: "method, sum(value)", tint: RowInk.kept) {
                            ForEach(now.output) { RowChip(text: "\($0.key) \($0.sum)", tint: RowInk.kept) }
                        } most: { ForEach(moments.last!.output) { RowChip(text: "\($0.key) \($0.sum)", tint: RowInk.kept) } }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .id("\(sorted) \(tight)")
        }
    }

    private func position(_ row: GroupingSketch.Row, _ sketch: GroupingSketch) -> Int { sketch.input.firstIndex { $0.id == row.id } ?? 0 }

    private func tint(_ key: String) -> Color { key == "pix" ? RowInk.left : key == "cartao" ? RowInk.right : RowInk.key }

    private func slot(_ box: GroupingSketch.Box?, lit: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous), ink = box.map { tint($0.key) } ?? Theme.secondary
        return VStack(spacing: 2) {
            FigureTitle(box?.key ?? " ", color: ink, mono: true)
            Text(box.map { "\($0.sum)" } ?? " ")
                .font(Theme.scaled(18, scale: scale, maxFactor: 1.4, weight: .bold).monospacedDigit())
                .foregroundStyle(Theme.text)
                .contentTransition(.numericText())
            FigureNote(box == nil ? lang.t("free", "livre") : lang.t("open", "aberta"))
        }
        .frame(width: 98 * scale.figureScale, height: 74 * scale.figureScale)
        .background(ink.opacity(box == nil ? 0 : lit ? 0.22 : 0.09), in: shape)
        .overlay(shape.strokeBorder(box == nil ? Theme.hairline : ink.opacity(lit ? 0.9 : 0.45), style: StrokeStyle(lineWidth: lit ? 1.8 : 1, dash: box == nil ? [4, 3] : [])))
        .accessibilityElement(children: .combine)
    }

    private func note(_ sketch: GroupingSketch, _ now: GroupingSketch.Moment) -> String {
        guard let row = now.row else {
            if !now.waiting.isEmpty {
                return lang.t("The two boxes are finished and go to the result. The memory is free for **the rows that were waiting**.", "As duas caixas estão prontas e vão para o resultado. A memória fica livre para **as linhas que esperavam**.")
            }
            if tight && !sorted {
                return lang.t("End of the second pass: the last box becomes a row too. The table needed three groups and **never had more than two boxes open**, at the cost of writing rows to disk and reading them back.",
                              "Fim da segunda passada: a última caixa também vira linha. Eram três grupos, e **nunca houve mais de duas caixas abertas**, ao custo de gravar linhas no disco e lê-las de volta.")
            }
            return sorted
                ? lang.t("End of the input: the last box closes. There was **never more than one open**, whatever the number of groups.", "Fim da entrada: a última caixa se fecha. **Nunca houve mais de uma aberta**, seja qual for o número de grupos.")
                : lang.t("Only now, at the end, do the boxes become rows: any of them could still receive a value. At most \(sketch.most) \(sketch.most == 1 ? "was" : "were") open.", "Só agora, no fim, as caixas viram linhas: até aqui, qualquer uma ainda podia receber um valor. No máximo, \(sketch.most) \(sketch.most == 1 ? "ficou aberta" : "ficaram abertas").")
        }
        switch now.act {
        case .opened:
            return sorted
                ? now.output.isEmpty
                    ? lang.t("The input comes sorted by the key. `\(row.key)` opens the box.", "A entrada vem ordenada pela chave. `\(row.key)` abre a caixa.")
                    : lang.t("The key changed to `\(row.key)`: the previous group **is finished**. Its box becomes a row and the same space is used again.", "A chave mudou para `\(row.key)`: o grupo anterior **terminou**. A caixa dele vira uma linha, e o mesmo espaço serve de novo.")
                : now.secondPass
                    ? lang.t("Second pass: `\(row.key)` comes back from disk and now finds a free box.", "Segunda passada: `\(row.key)` volta do disco e agora acha uma caixa livre.")
                    : lang.t("First `\(row.key)`: a new box is opened, and it stays open.", "Primeiro `\(row.key)`: abre-se uma caixa nova, que fica aberta.")
        case .spilled:
            return lang.t("`\(row.key)` has no box and there is no room for another: the row **goes to disk**. The plan shows this as `Batches` and `Disk Usage`.", "`\(row.key)` não tem caixa, e não cabe outra: a linha **vai para o disco**. O plano mostra isso em `Batches` e `Disk Usage`.")
        default:
            return lang.t("`\(row.key)` already has a box: it adds \(row.value) and keeps no row.", "`\(row.key)` já tem caixa: ela soma \(row.value) e não guarda linha nenhuma.")
        }
    }
}
