import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Capítulo 15: como as estatísticas de uma coluna viram uma estimativa.
enum C15StatisticsFigures: String, FigureGroup {
    case histogramSelectivity = "histogram-selectivity"

    var body: some View { HistogramFigure() }
}

private struct HistogramFigure: View {
    private enum Column: Hashable { case value, client }

    @Environment(\.appLanguage) private var lang
    @Environment(\.figureStep) private var photographed
    @State private var chosen = Column.value

    private var column: Column { photographed.map { $0 == 0 ? .value : .client } ?? chosen }

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Condition", "Condição"), selection: Binding { column } set: { chosen = $0 }, options: [
                (.value, "valor < …"), (.client, "cliente_id = …"),
            ])
            switch column {
            case .value: BucketStage()
            case .client: CommonValuesStage()
            }
        }
    }
}

/// `valor < x`: os 100 baldes de 1% das linhas, cada um com a largura dos limites dele.
private struct BucketStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var value = 100.0

    var body: some View {
        let cut = OrderStatistics.below(value), s = scale.figureScale
        VStack(spacing: 14) {
            QueryText("WHERE valor < \(Int(value))", reserving: ["WHERE valor < 1000"])
            buckets(cut).frame(height: 74 * s)
            magnified(cut)
            HStack(spacing: 10) {
                Slider(value: Binding { value } set: { value = $0.rounded() }, in: 2...1000)
                    .controlSize(.small).labelsHidden()
                    .frame(maxWidth: 320 * s)
                    .accessibilityLabel(lang.t("Value of the condition", "Valor da condição"))
                Text(verbatim: lang.grouped(Int(value))).font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit()).foregroundStyle(AccessInk.now)
                    .frame(width: 44 * s, alignment: .leading)
            }
            ScoreRow {
                ScoreTile(lang.grouped(cut.estimate), lang.t("the planner expects", "o planner espera"), tint: AccessInk.now, minimum: 130)
                ScoreTile(lang.grouped(OrderStatistics.realBelow(value)), lang.t("rows in the table", "linhas na tabela"), tint: AccessInk.kept, minimum: 130)
            }
            FigureNote(note(cut), reserving: [note(OrderStatistics.below(995))], lines: .center).frame(maxWidth: 560 * s)
        }
        .frame(maxWidth: 640 * s)
    }

    private func note(_ cut: OrderStatistics.Cut) -> String {
        let part = lang.fraction(cut.part, digits: 2)
        return lang.t("**\(cut.full) whole buckets** to the left, plus \(part) of the next one: (\(cut.full) + \(part)) ÷ 100 × 200,000 rows. The bounds come from a sample, so the bill is off by a little.",
                      "**\(cut.full) baldes inteiros** à esquerda, mais \(part) do seguinte: (\(cut.full) + \(part)) ÷ 100 × 200.000 linhas. Os limites vêm de uma amostra, e por isso a conta erra por pouco.")
    }

    private func buckets(_ cut: OrderStatistics.Cut) -> some View {
        let bounds = OrderStatistics.bounds, first = bounds[0], span = bounds.last! - first
        return Canvas { context, size in
            func x(_ v: Double) -> CGFloat { (v - first) / span * size.width }
            for i in 0..<(bounds.count - 1) {
                let left = x(bounds[i]), right = x(bounds[i + 1])
                let box = CGRect(x: left, y: 0, width: max(right - left - 1, 1), height: size.height)
                context.fill(Path(box), with: .color(i < cut.full ? AccessInk.kept.opacity(0.6) : AccessInk.table.opacity(0.18)))
                if i == cut.full, cut.part > 0 {
                    context.fill(Path(CGRect(x: left, y: 0, width: max(box.width * cut.part, 1), height: size.height)), with: .color(AccessInk.now))
                }
            }
            let at = min(x(value), size.width - 1)
            context.fill(Path(CGRect(x: at - 1, y: 0, width: 2, height: size.height)), with: .color(AccessInk.now))
        }
        .contentShape(Rectangle())
        .overlay {
            GeometryReader { box in
                Color.clear.contentShape(Rectangle()).gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                    value = min(max((drag.location.x / box.size.width * span + first).rounded(), 2), 1000)
                })
            }
        }
        .accessibilityLabel(lang.t("The histogram of valor: 100 buckets with 1% of the rows each", "O histograma de valor: 100 baldes com 1% das linhas cada"))
    }

    /// O balde cortado, de perto.
    private func magnified(_ cut: OrderStatistics.Cut) -> some View {
        let bounds = OrderStatistics.bounds, i = min(cut.full, bounds.count - 2), s = scale.figureScale
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return HStack(spacing: 8) {
            bound(bounds[i])
            VStack(spacing: 3) {
                Text(lang.t("bucket \(i + 1)", "balde \(i + 1)")).font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit()).foregroundStyle(AccessInk.now)
                ZStack(alignment: .leading) {
                    shape.fill(AccessInk.table.opacity(0.18))
                    Rectangle().fill(AccessInk.now.opacity(0.75)).frame(width: 180 * s * cut.part)
                }
                .frame(width: 180 * s, height: 16 * s)
                .clipShape(shape)
                .overlay(shape.strokeBorder(AccessInk.now))
                Text(lang.t("\(lang.percent(cut.part * 100)) of its width", "\(lang.percent(cut.part * 100)) da largura")).font(Theme.scaled(11, scale: scale, maxFactor: 1.4).monospacedDigit()).foregroundStyle(Theme.secondary)
            }
            bound(bounds[i + 1])
        }
        .accessibilityElement(children: .combine)
    }

    private func bound(_ value: Double) -> some View {
        Text(lang.fraction(value, digits: 2))
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4).monospacedDigit())
            .foregroundStyle(Theme.secondary)
            .frame(width: 58 * scale.figureScale)
    }
}

/// `cliente_id = x`: a lista dos mais comuns e, para quem está fora dela, a média.
private struct CommonValuesStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var client = 300.0
    @State private var chosenFull = false

    private var full: Bool { photographed.map { $0 == 2 } ?? chosenFull }
    private static let shown = 1...600

    var body: some View {
        let id = Int(client), s = scale.figureScale
        let expected = OrderStatistics.expected(client: id, full: full), real = OrderStatistics.orders[id]
        VStack(spacing: 14) {
            QueryText("WHERE cliente_id = \(id)", reserving: ["WHERE cliente_id = 600"])
            FigurePicker(label: lang.t("Statistics target", "Alvo de estatística"), selection: Binding { full } set: { chosenFull = $0 }, options: [
                (false, lang.t("STATISTICS 100, the default", "STATISTICS 100, o padrão")), (true, "STATISTICS 1000"),
            ])
            bars.frame(height: 130 * s)
            FlowLayout(spacing: 14) {
                key(AccessInk.now, lang.t("what the planner expects", "o que o planner espera"))
                key(AccessInk.table.opacity(0.45), lang.t("orders the customer has", "pedidos que o cliente tem"))
            }
            HStack(spacing: 10) {
                Slider(value: Binding { client } set: { client = $0.rounded() }, in: 1...600)
                    .controlSize(.small).labelsHidden()
                    .frame(maxWidth: 320 * s)
                    .accessibilityLabel(lang.t("Customer", "Cliente"))
                Text(verbatim: "\(id)").font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit()).foregroundStyle(AccessInk.now)
                    .frame(width: 44 * s, alignment: .leading)
            }
            ScoreRow {
                ScoreTile(lang.grouped(expected), lang.t("the planner expects", "o planner espera"), tint: AccessInk.now, minimum: 130)
                ScoreTile(lang.grouped(real), lang.t("rows in the table", "linhas na tabela"), tint: AccessInk.kept, minimum: 130)
            }
            FigureNote(note(id), reserving: [notes.listed, notes.average, notes.full], lines: .center).frame(maxWidth: 560 * s)
        }
        .frame(maxWidth: 640 * s)
        .animation(.snappy, value: full)
    }

    private var notes: (listed: String, average: String, full: String) {
        (lang.t("This customer is **on the list** of the 100 most common: the estimate is its share of the sample times the size of the table.",
                "Este cliente está **na lista** dos 100 mais comuns: a estimativa é a fração dele na amostra vezes o tamanho da tabela."),
         lang.t("This customer is **not on the list**. All those outside it get the same average, 4 rows, whether they have 1 order or 60.",
                "Este cliente está **fora da lista**. Todos os de fora recebem a mesma média, 4 linhas, tenham 1 pedido ou 60."),
         lang.t("With target 1000, `ANALYZE` reads 300,000 rows, more than the table has, and the list holds 1,000 customers with the exact count.",
                "Com alvo 1000, o `ANALYZE` lê 300 mil linhas, mais do que a tabela tem, e a lista guarda mil clientes com a conta exata."))
    }

    private func note(_ id: Int) -> String { full ? notes.full : OrderStatistics.common[id] != nil ? notes.listed : notes.average }

    private func key(_ tint: Color, _ text: String) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 3).fill(tint).frame(width: 12, height: 12)
            Text(text).font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary).fixedSize()
        }
    }

    /// A altura é logarítmica: o cliente 1 tem 4.309 pedidos, e o 600, 20.
    private var bars: some View {
        Canvas { context, size in
            let unit = size.width / CGFloat(Self.shown.count), top = log10(6000.0)
            func height(_ rows: Int) -> CGFloat { rows < 1 ? 0 : max(log10(Double(rows)) / top, 0.02) * (size.height - 4) }
            for id in Self.shown {
                let x = CGFloat(id - 1) * unit, on = id == Int(client)
                let real = height(OrderStatistics.orders[id])
                context.fill(Path(CGRect(x: x, y: size.height - real, width: unit, height: real)), with: .color(on ? AccessInk.kept : AccessInk.table.opacity(0.3)))
                let guess = height(OrderStatistics.expected(client: id, full: full))
                context.fill(Path(CGRect(x: x, y: size.height - guess - 1, width: max(unit, 1.5), height: 2.5)), with: .color(AccessInk.now))
            }
            let x = (client - 0.5) * unit
            context.stroke(Path { $0.move(to: CGPoint(x: x, y: 0)); $0.addLine(to: CGPoint(x: x, y: size.height)) }, with: .color(AccessInk.now.opacity(0.6)), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
        }
        .overlay {
            GeometryReader { box in
                Color.clear.contentShape(Rectangle()).gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                    client = min(max((drag.location.x / box.size.width * 600).rounded(.up), 1), 600)
                })
            }
        }
        .accessibilityLabel(lang.t("Orders of customers 1 to 600, and the estimate for each", "Pedidos dos clientes 1 a 600, e a estimativa de cada um"))
    }
}
