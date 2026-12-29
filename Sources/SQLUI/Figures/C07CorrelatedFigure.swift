import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Uma linha de fora por passo: quantas vezes a consulta de dentro roda, e com que valor no lugar da correlação.
struct CorrelatedFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var mode = CorrelatedSketch.Mode.correlated

    var body: some View {
        let sketch = CorrelatedSketch(mode), moments = sketch.moments
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Average", "Média"), selection: $mode, options: [
                (.correlated, lang.t("correlated", "correlacionada")),
                (.once, lang.t("not correlated", "não correlacionada")),
                (.grouped, lang.t("group once, join", "agregar uma vez e juntar")),
            ])
            FigureSteps(notes: moments.indices.map { note(sketch, $0) }, pace: .milliseconds(2000)) { step in
                let now = moments[step]
                VStack(spacing: 14) {
                    QueryLines(query, lit: [now.running ? 1 : now.outer == nil ? -1 : 0])
                    SideBySide(minimum: 600) {
                        panel(lang.t("outer: `produtos p`", "de fora: `produtos p`"), RowInk.left) { outer(sketch, now) }
                        panel(inside(now), RowInk.work) { inner(now) }
                    }
                    HStack(spacing: 24) {
                        FigureCount(value: "\(now.runs)", label: lang.t("times the inner one ran", "vezes que a de dentro rodou"), tint: RowInk.work, minimum: 150)
                        FigureCount(value: "\(now.read)", label: lang.t("rows it read", "linhas lidas por ela"), tint: RowInk.work, minimum: 110)
                    }
                }
            }
            .id(mode)
        }
    }

    private var query: [(part: Int?, text: String)] {
        switch mode {
        case .correlated: [(0, "SELECT p.id FROM produtos p WHERE p.preco > ("), (1, "  SELECT avg(q.preco) FROM produtos q"), (1, "  WHERE q.categoria_id = p.categoria_id"), (0, ")")]
        case .once: [(0, "SELECT p.id FROM produtos p WHERE p.preco > ("), (1, "  SELECT avg(q.preco) FROM produtos q"), (0, ")"), (nil, " ")]
        case .grouped: [(0, "SELECT p.id FROM produtos p JOIN ("), (1, "  SELECT categoria_id, avg(preco) AS media"), (1, "  FROM produtos GROUP BY categoria_id"), (0, ") m USING (categoria_id) WHERE p.preco > m.media")]
        }
    }

    private func money(_ value: Double) -> String { lang.cents(value * 100) }

    // MARK: - As duas consultas

    private func panel(_ title: String, _ tint: Color, @ViewBuilder content: () -> some View) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        return VStack(alignment: .leading, spacing: 8) {
            FigureNote(title, color: tint)
            content()
        }
        .padding(11)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(tint.opacity(0.06), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.35)))
    }

    private func outer(_ sketch: CorrelatedSketch, _ now: CorrelatedSketch.Moment) -> some View {
        VStack(spacing: 4) {
            ForEach(Array(CorrelatedSketch.rows.enumerated()), id: \.offset) { i, row in
                let judged = i < now.judged, passes = sketch.passes(row)
                line(row, tint: RowInk.left, lit: now.outer == i, faded: judged && !passes && now.outer != i) {
                    Image(systemName: passes ? "checkmark.circle.fill" : "xmark.circle")
                        .foregroundStyle(passes ? RowInk.kept : RowInk.dropped)
                        .opacity(judged ? 1 : 0)
                        .accessibilityLabel(judged ? passes ? lang.t("passes", "passa") : lang.t("dropped", "cai") : "")
                }
            }
        }
    }

    private func inside(_ now: CorrelatedSketch.Moment) -> String {
        guard mode == .correlated else { return mode == .once ? lang.t("inner: no reference to `p`", "de dentro: nada de `p`") : lang.t("inner: one average per category", "de dentro: uma média por categoria") }
        guard let category = now.category else { return lang.t("inner: `q.categoria_id = p.categoria_id`", "de dentro: `q.categoria_id = p.categoria_id`") }
        return lang.t("inner: `q.categoria_id = \(category)`", "de dentro: `q.categoria_id = \(category)`")
    }

    @ViewBuilder
    private func inner(_ now: CorrelatedSketch.Moment) -> some View {
        VStack(spacing: 4) {
            ForEach(CorrelatedSketch.rows, id: \.id) { row in
                let mine = now.running && (mode != .correlated || row.category == now.category)
                line(row, tint: RowInk.work, lit: mine, faded: now.running && !mine) { EmptyView() }
            }
        }
        FlowLayout(spacing: 8) {
            if mode == .grouped {
                ForEach([3, 9], id: \.self) { category in
                    ValueBox(text: now.runs == 0 ? "\(category): …" : "\(category): \(money(CorrelatedSketch.average(category)))", tint: RowInk.work, look: now.outer != nil && now.category == category ? .lit : now.runs == 0 ? .faded : .idle, height: 28, size: 13)
                }
            } else {
                ValueBox(text: now.average.map { "avg = \(money($0))" } ?? "avg = …", tint: RowInk.work, look: now.average == nil ? .faded : .lit, height: 28, size: 13)
            }
            if mode == .once, now.runs > 0 { FigureNote(lang.t("kept: `InitPlan`", "guardada: `InitPlan`")).padding(.top, 6) }
        }
    }

    private func line(_ row: CorrelatedSketch.Row, tint: Color, lit: Bool, faded: Bool, @ViewBuilder mark: () -> some View) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return HStack(spacing: 8) {
            Text("\(row.id)").frame(width: 20 * scale.figureScale, alignment: .trailing).foregroundStyle(Theme.secondary)
            Text("cat \(row.category)").foregroundStyle(lit ? tint : Theme.secondary)
            Spacer(minLength: 4)
            Text(money(row.price)).fontWeight(lit ? .bold : .regular)
            mark()
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
        .foregroundStyle(faded ? Theme.secondary : Theme.text)
        .lineLimit(1)
        .padding(.horizontal, 8)
        .frame(height: 24 * scale.figureScale)
        .background(tint.opacity(lit ? 0.22 : 0.05), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(lit ? 0.8 : 0.15)))
        .opacity(faded ? 0.65 : 1)
        .accessibilityElement(children: .combine)
    }

    // MARK: - As notas

    private func note(_ sketch: CorrelatedSketch, _ step: Int) -> String {
        let now = sketch.moments[step], last = step == sketch.moments.count - 1
        if step == 0 {
            switch mode {
            case .correlated: return lang.t("The inner query mentions `p.categoria_id`, which only exists once there is an outer row.", "A consulta de dentro cita `p.categoria_id`, que só existe quando há uma linha de fora.")
            case .once: return lang.t("Another question: above the **overall** average. The inner query doesn't mention `p`.", "Outra pergunta: acima da média **geral**. A consulta de dentro não cita `p`.")
            case .grouped: return lang.t("The same question as the correlated one, written with a `JOIN`.", "A mesma pergunta da correlacionada, escrita com `JOIN`.")
            }
        }
        if last {
            switch mode {
            case .correlated: return lang.t("Five outer rows, five runs. In the plan: `SubPlan` with **`loops=5`**. With a million rows, a million.", "Cinco linhas de fora, cinco execuções. No plano: `SubPlan` com **`loops=5`**. Com um milhão de linhas, um milhão.")
            case .once: return lang.t("One run, however many outer rows there are.", "Uma execução, não importa quantas linhas há fora.")
            case .grouped: return lang.t("The same three rows as the correlated one, reading the table **twice** in all: once per side.", "As mesmas três linhas da correlacionada, lendo a tabela **duas vezes** ao todo: uma por lado.")
            }
        }
        guard let i = now.outer else {
            return mode == .once
                ? lang.t("The inner query runs first, **once**, and the value is kept.", "A de dentro roda antes, **uma vez**, e o valor fica guardado.")
                : lang.t("The two averages are computed in a **single** pass over the table.", "As duas médias saem de uma **única** passada pela tabela.")
        }
        let row = CorrelatedSketch.rows[i], average = money(now.average ?? 0), price = money(row.price)
        let verdict = sketch.passes(row) ? lang.t("\(price) is above \(average): it **passes**.", "\(price) é maior que \(average): **passa**.") : lang.t("\(price) is not above \(average): **dropped**.", "\(price) não é maior que \(average): **cai**.")
        switch mode {
        case .correlated: return (i > 0 && CorrelatedSketch.rows[i - 1].category == row.category
            ? lang.t("The category is \(row.category) again, and the inner query **runs again**. ", "A categoria é \(row.category) outra vez, e a de dentro **roda de novo**. ")
            : lang.t("With \(row.category) in place of `p.categoria_id`, the inner query runs. ", "Com \(row.category) no lugar de `p.categoria_id`, a de dentro roda. ")) + verdict
        case .once: return lang.t("The kept value is enough. ", "Basta o valor guardado. ") + verdict
        case .grouped: return lang.t("Looks up category \(row.category) in the small table. ", "Procura a categoria \(row.category) na tabelinha. ") + verdict
        }
    }
}
