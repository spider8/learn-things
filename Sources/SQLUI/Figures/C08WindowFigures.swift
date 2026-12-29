import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Capítulo 8: window functions.
enum C08WindowFigures: String, FigureGroup {
    case overGroup = "window-vs-group-by"
    case ties = "ranking-ties"
    case windowFrame = "window-frame"
    case islands = "gaps-and-islands"

    var body: some View {
        switch self {
        case .overGroup: WindowVersusGroupFigure()
        case .ties: RankingTiesFigure()
        case .windowFrame: WindowFrameFigure()
        case .islands: IslandsFigure()
        }
    }
}

/// A moldura anda pelas linhas. A régua embaixo é a da unidade escolhida, e as células mudam de lugar
/// nela: lado a lado em `ROWS`, no próprio valor em `RANGE`, juntas por empate em `GROUPS`.
private struct WindowFrameFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var sample = Sample.ties
    @State private var unit = FrameSketch.Unit.range
    @State private var start = FrameSketch.Bound.preceding(1)
    @State private var end = FrameSketch.Bound.currentRow
    @State private var exclude = FrameSketch.Exclude.noOthers
    @State private var function = FrameSketch.Function.sum

    private enum Sample { case ties, sales }

    private var sketch: FrameSketch {
        switch sample {
        case .ties: FrameSketch(keys: FrameSketch.ties, unit: unit, start: start, end: end, exclude: exclude)
        case .sales: FrameSketch(keys: FrameSketch.sales.map(\.day), values: FrameSketch.sales.map(\.cents), unit: unit, start: .preceding(6))
        }
    }

    var body: some View {
        let sketch = sketch
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Example", "Exemplo"), selection: $sample.animation(.smooth), options: [
                (.ties, lang.t("numbers with a tie", "números com empate")), (.sales, lang.t("sales per day", "vendas por dia")),
            ])
            .onChange(of: sample) { if sample == .sales, unit == .groups { unit = .rows } }
            controls
            LiveSQL(sql(sketch), reserving: longest)
            FigureSteps(notes: sketch.keys.indices.map { note(sketch, $0) }, start: sample == .ties ? 2 : 6) { row in
                VStack(spacing: 12) {
                    FrameStage(sketch: sketch, row: row, bars: sample == .sales, results: sample == .ties ? sketch.keys.indices.map { text(sketch.result(function, of: $0)) } : nil,
                               function: function.rawValue)
                    if sample == .sales { averages(row) }
                }
            }
            .id(sample)
        }
    }

    // MARK: Os seletores

    private var controls: some View {
        FlowLayout(spacing: 12) {
            if sample == .ties {
                FigureMenu(lang.t("Function", "Função"), selection: $function.animation(.smooth), options: [.sum, .firstValue, .lastValue].map { ($0, $0.rawValue) })
            }
            FigureMenu(lang.t("Unit", "Unidade"), selection: $unit.animation(.smooth), options: (sample == .ties ? FrameSketch.Unit.allCases : [.rows, .range]).map { ($0, $0.rawValue) })
            if sample == .ties {
                FigureMenu(lang.t("Starts at", "Começa em"), selection: $start.animation(.smooth), options: [.unboundedPreceding, .preceding(2), .preceding(1), .currentRow].map { ($0, name($0)) })
                FigureMenu(lang.t("Ends at", "Termina em"), selection: $end.animation(.smooth), options: [.currentRow, .following(1), .unboundedFollowing].map { ($0, name($0)) })
                FigureMenu("EXCLUDE", selection: $exclude.animation(.smooth), options: FrameSketch.Exclude.allCases.map { ($0, $0.rawValue) })
            }
        }
    }

    private func name(_ bound: FrameSketch.Bound) -> String {
        switch bound {
        case .unboundedPreceding: "UNBOUNDED PRECEDING"
        case .preceding(let n): "\(n) PRECEDING"
        case .currentRow: "CURRENT ROW"
        case .following(let n): "\(n) FOLLOWING"
        case .unboundedFollowing: "UNBOUNDED FOLLOWING"
        }
    }

    private func sql(_ sketch: FrameSketch) -> String {
        switch sample {
        case .ties: "\(function.rawValue)(x) OVER (\n  ORDER BY x\n  \(sketch.clause().replacing(" EXCLUDE", with: "\n  EXCLUDE"))\n)"
        case .sales: "avg(receita) OVER (\n  ORDER BY dia\n  \(sketch.clause(offset: { unit == .range ? "interval '\($0) days'" : "\($0)" }))\n)"
        }
    }

    private var longest: [String] {
        sample == .ties ? ["first_value(x) OVER (\n  ORDER BY x\n  \(FrameSketch(keys: [], unit: .groups, start: .unboundedPreceding, end: .unboundedFollowing, exclude: .currentRow).clause().replacing(" EXCLUDE", with: "\n  EXCLUDE"))\n)"]
            : ["avg(receita) OVER (\n  ORDER BY dia\n  RANGE BETWEEN interval '6 days' PRECEDING AND CURRENT ROW\n)"]
    }

    // MARK: As médias, uma ao lado da outra

    private func averages(_ row: Int) -> some View {
        HStack(spacing: 10) {
            ForEach([FrameSketch.Unit.rows, .range], id: \.self) { other in
                let sketch = FrameSketch(keys: FrameSketch.sales.map(\.day), values: FrameSketch.sales.map(\.cents), unit: other, start: .preceding(6))
                FigureCount(value: lang.cents(sketch.result(.avg, of: row) ?? 0),
                            label: other == .rows ? lang.t("average of 7 rows", "média de 7 linhas") : lang.t("average of 7 days", "média de 7 dias"),
                            tint: RowInk.work, lit: unit == other)
            }
        }
    }

    // MARK: As notas

    private func text(_ value: Double?) -> String { value.map { "\(Int($0))" } ?? "NULL" }

    private func note(_ sketch: FrameSketch, _ row: Int) -> String {
        let seen = sketch.frame(of: row)
        if sample == .sales {
            let first = sketch.keys[seen[0]], day = sketch.keys[row], span = day - first + 1
            return unit == .rows
                ? lang.t("Day \(day): the frame counts rows and goes back to day \(first). \(seen.count == 1 ? "It is **1 row**, and it covers" : "They are **\(seen.count) rows**, and they cover") **\(lang.many(span, "day", "days", "dia", "dias"))** of the calendar.",
                         "Dia \(day): a moldura conta linhas e volta até o dia \(first). São **\(lang.many(seen.count, "row", "rows", "linha", "linhas"))**, que cobrem **\(lang.many(span, "day", "days", "dia", "dias"))** do calendário.")
                : lang.t("Day \(day): the frame goes from day \(max(day - 6, 1)) to day \(day), always 7 days of the calendar. Only **\(lang.many(seen.count, "day", "days", "dia", "dias"))** in it had sales.",
                         "Dia \(day): a moldura vai do dia \(max(day - 6, 1)) ao dia \(day), sempre 7 dias do calendário. Só **\(lang.many(seen.count, "day", "days", "dia", "dias"))** dela \(seen.count == 1 ? "teve" : "tiveram") venda.")
        }
        let values = seen.map { "\(sketch.keys[$0])" }
        let removed = sketch.bounded(row).count - seen.count
        var note = lang.t("Current row: x = \(sketch.keys[row]). ", "Linha atual: x = \(sketch.keys[row]). ")
        if seen.isEmpty {
            note += lang.t("Nothing is left in the frame, and the result is `NULL`.", "Não sobra nada na moldura, e o resultado é `NULL`.")
        } else {
            switch function {
            case .sum, .avg: note += lang.t("Sum of the frame: ", "Soma da moldura: ") + (values.count == 1 ? "**\(values[0])**." : values.joined(separator: " + ") + " = **\(text(sketch.result(.sum, of: row)))**.")
            case .firstValue: note += lang.t("`first_value` takes the first row of the frame: **\(values[0])**.", "`first_value` pega a primeira linha da moldura: **\(values[0])**.")
            case .lastValue: note += lang.t("`last_value` takes the last row of the frame: **\(values.last!)**.", "`last_value` pega a última linha da moldura: **\(values.last!)**.")
                if end == .currentRow, exclude == .noOthers { note += lang.t(" The frame ends here, so the answer is always the row's own value.", " A moldura termina aqui, e a resposta é sempre o valor da própria linha.") }
            }
        }
        if removed > 0 {
            note += lang.t(" `EXCLUDE` took \(lang.many(removed, "row", "rows", "linha", "linhas")) out.", " O `EXCLUDE` tirou \(lang.many(removed, "row", "rows", "linha", "linhas")).")
        }
        return note
    }
}

/// As linhas na régua da unidade, com a moldura da linha atual por trás.
private struct FrameStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let sketch: FrameSketch
    let row: Int
    /// As vendas têm uma barra por dia; os números, a célula e o resultado embaixo.
    let bars: Bool
    let results: [String]?
    let function: String

    private static let barRoom: CGFloat = 74

    var body: some View {
        let s = scale.figureScale
        let cell: CGFloat = (bars ? 25 : 34) * s
        let top: CGFloat = 18 * s + (bars ? Self.barRoom * s : 0)
        let axis = top + cell + 16 * s
        GeometryReader { box in
            let ruler = Ruler(sketch: sketch, width: box.size.width, widest: cell)
            ZStack(alignment: .topLeading) {
                band(ruler, top: 18 * s, height: axis - 26 * s, width: box.size.width)
                scaleLine(ruler, y: axis, s: s, width: box.size.width)
                ForEach(sketch.keys.indices, id: \.self) { i in
                    let look = look(i)
                    let x = ruler.center(of: i)
                    if bars {
                        let height = Self.barRoom * s * CGFloat(sketch.values[i]) / CGFloat(sketch.values.max() ?? 1)
                        UnevenRoundedRectangle(topLeadingRadius: 3, topTrailingRadius: 3)
                            .fill(look == .lit ? RowInk.work : Theme.tertiary.opacity(0.45))
                            .frame(width: ruler.cell * 0.62, height: max(height, 2))
                            .position(x: x, y: top - 5 * s - max(height, 2) / 2)
                    }
                    ValueBox(text: bars ? String(format: "%02d", sketch.keys[i]) : "\(sketch.keys[i])", tint: look == .idle ? nil : RowInk.work, look: look,
                             width: ruler.cell / s, height: bars ? 25 : 34, size: bars ? 12 : 16)
                        .position(x: x, y: top + cell / 2)
                    if i == row {
                        Image(systemName: "arrowtriangle.down.fill")
                            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
                            .foregroundStyle(RowInk.key)
                            .position(x: x, y: 7 * s)
                    }
                    if let results {
                        Text(results[i])
                            .font(Theme.scaled(results[i] == "NULL" ? 12 : 16, scale: scale, maxFactor: 1.4, weight: i == row ? .bold : .regular, design: .monospaced))
                            .foregroundStyle(i == row ? RowInk.key : Theme.secondary)
                            .contentTransition(.numericText())
                            .position(x: x, y: axis + 58 * s)
                    }
                }
                if results != nil {
                    FigureNote(lang.t("`\(function)` of each row", "`\(function)` de cada linha"), lines: .center)
                        .frame(width: box.size.width)
                        .position(x: box.size.width / 2, y: axis + 80 * s)
                }
            }
        }
        .frame(height: axis + (results == nil ? 42 : 90) * s)
        .frame(maxWidth: (bars ? 700 : 460) * s)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Rows \(sketch.keys.map(String.init).joined(separator: ", ")). Current row \(row + 1).", "Linhas \(sketch.keys.map(String.init).joined(separator: ", ")). Linha atual \(row + 1)."))
        .accessibilityValue(lang.t("Frame: ", "Moldura: ") + sketch.frame(of: row).map { "\(sketch.keys[$0])" }.joined(separator: ", "))
    }

    private func look(_ i: Int) -> RowLook {
        if sketch.frame(of: row).contains(i) { return .lit }
        return sketch.bounded(row).contains(i) ? .gone : .idle
    }

    /// A moldura vai de um limite ao outro da régua, com ou sem linha em cada ponto dela.
    private func band(_ ruler: Ruler, top: CGFloat, height: CGFloat, width: CGFloat) -> some View {
        let span = ruler.band(sketch.limits(of: row))
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        return shape.fill(RowInk.work.opacity(0.13))
            .overlay(shape.strokeBorder(RowInk.work.opacity(0.75), lineWidth: 1.5))
            .frame(width: max(span.upperBound - span.lowerBound, 0), height: height + 14)
            .offset(x: span.lowerBound, y: top - 7)
    }

    private func scaleLine(_ ruler: Ruler, y: CGFloat, s: CGFloat, width: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            Path { path in
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: width, y: y))
                for mark in ruler.marks {
                    path.move(to: CGPoint(x: mark.x, y: y - 4))
                    path.addLine(to: CGPoint(x: mark.x, y: y + 4))
                }
            }
            .stroke(Theme.tertiary, lineWidth: 1.2)
            ForEach(ruler.marks, id: \.text) { mark in
                Text(mark.text)
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, design: .monospaced))
                    .foregroundStyle(Theme.secondary)
                    .position(x: mark.x, y: y + 13 * s)
            }
            FigureNote(caption, lines: .center)
                .frame(width: width)
                .position(x: width / 2, y: y + 32 * s)
        }
    }

    private var caption: String {
        switch sketch.unit {
        case .rows: lang.t("ruler of `ROWS`: the position of the row", "régua do `ROWS`: a posição da linha")
        case .range: bars ? lang.t("ruler of `RANGE`: the calendar", "régua do `RANGE`: o calendário") : lang.t("ruler of `RANGE`: the value of x", "régua do `RANGE`: o valor de x")
        case .groups: lang.t("ruler of `GROUPS`: the tie group", "régua do `GROUPS`: o grupo de empate")
        }
    }
}

/// Onde cada linha, cada marca e a moldura caem na largura, conforme a unidade.
private struct Ruler {
    let sketch: FrameSketch
    let width: CGFloat
    /// O lado que a célula teria se coubesse.
    let widest: CGFloat

    /// Os pontos da régua: posições, valores (com uma folga dos dois lados) ou grupos.
    private var points: ClosedRange<Int> {
        switch sketch.unit {
        case .rows: 0...(sketch.keys.count - 1)
        case .range: sketch.keys[0]...sketch.keys.last!
        case .groups: 0...sketch.groups.last!
        }
    }

    private var slot: CGFloat { width / CGFloat(points.count) }
    /// Um par de empatados precisa caber num ponto da régua, com a folga da moldura.
    var cell: CGFloat { min(widest, Set(sketch.keys).count < sketch.keys.count ? slot / 2 - 6 : slot - 3) }
    private func x(_ point: Int) -> CGFloat { slot * (CGFloat(point - points.lowerBound) + 0.5) }

    /// Empatados dividem o ponto, lado a lado.
    func center(of row: Int) -> CGFloat {
        guard sketch.unit != .rows else { return x(row) }
        let tied = sketch.keys.indices.filter { sketch.keys[$0] == sketch.keys[row] }
        return x(sketch.position(row)) + (CGFloat(row - tied[0]) - CGFloat(tied.count - 1) / 2) * (cell + 1)
    }

    var marks: [(text: String, x: CGFloat)] {
        points.map { point in
            let text = switch sketch.unit {
            case .rows: "\(point + 1)"
            case .range: "\(point)"
            case .groups: "\(point + 1)"
            }
            return (text, x(point))
        }
    }

    func band(_ limits: (from: Int?, to: Int?)) -> Range<CGFloat> {
        // Meia célula de cada lado do ponto, ou o par de empatados inteiro.
        let tied = sketch.unit != .rows && Set(sketch.keys).count < sketch.keys.count
        let half = min((tied ? cell : cell / 2) + 6, slot / 2)
        let from = limits.from.map { max(x($0) - half, 0) } ?? 0
        let to = limits.to.map { min(x($0) + half, width) } ?? width
        return from..<max(from, to)
    }
}
