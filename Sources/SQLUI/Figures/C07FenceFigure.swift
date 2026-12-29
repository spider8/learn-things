import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// O filtro antes ou depois da CTE: onde ele fica decide quantas linhas saem do disco.
struct FenceFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var twice = false
    @State private var keyword = FenceSketch.Keyword.none
    @State private var volatile = false
    @Namespace private var filters

    var body: some View {
        let sketch = FenceSketch(twice: twice, keyword: keyword, volatile: volatile)
        VStack(spacing: 14) {
            FlowLayout(spacing: 14) {
                FigureMenu(lang.t("References to the CTE", "Referências à CTE"), selection: $twice, options: [(false, "1"), (true, "2")])
                FigureMenu(lang.t("Keyword", "Palavra-chave"), selection: $keyword, options: FenceSketch.Keyword.allCases.map { ($0, $0 == .none ? lang.t("none", "nenhuma") : $0.rawValue) })
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            FigureCheck(lang.t("`random()` inside the CTE", "`random()` dentro da CTE"), isOn: $volatile).frame(maxWidth: .infinity, alignment: .leading)
            LiveSQL(text(sketch), reserving: [text(FenceSketch(twice: true, keyword: .not, volatile: true))])
            VStack(spacing: 6) {
                stage(lang.t("read from `eventos`", "lido de `eventos`"), RowInk.left, part: sketch.fenced ? 1 : 0,
                      value: sketch.fenced ? rows(FenceSketch.table) : sketch.kept.map(rows).joined(separator: " + "),
                      detail: sketch.fenced ? lang.t("the whole table, \(lang.many(sketch.pages, "page", "pages", "página", "páginas"))", "a tabela inteira, \(lang.many(sketch.pages, "page", "pages", "página", "páginas"))") : lang.t("through the index, \(lang.many(sketch.pages, "page", "pages", "página", "páginas"))", "pelo índice, \(lang.many(sketch.pages, "page", "pages", "página", "páginas"))"),
                      filtered: !sketch.fenced, sketch)
                FigureArrow(symbol: "arrow.down")
                stage(lang.t("kept in the CTE `e`", "guardado na CTE `e`"), RowInk.work, part: sketch.fenced ? 1 : nil,
                      value: sketch.fenced ? rows(FenceSketch.table) : lang.t("nothing", "nada"),
                      detail: sketch.stored.map { "\(lang.decimal(Double($0), digits: 0)) kB" } ?? lang.t("the CTE dissolved into the query", "a CTE sumiu dentro da consulta"),
                      filtered: sketch.fenced, sketch)
                FigureArrow(symbol: "arrow.down")
                stage(lang.t("goes on to the rest of the query", "segue para o resto da consulta"), RowInk.kept, part: 0, value: sketch.kept.map(rows).joined(separator: " + "), detail: "", filtered: nil, sketch)
            }
            .frame(maxWidth: 560 * scale.figureScale)
            FigureNote(note(sketch.reason), reserving: [.asked, .volatile, .twice, .once, .refused].map(note), lines: .center).frame(maxWidth: 560)
        }
        .animation(.smooth(duration: 0.4), value: sketch.fenced)
        .animation(.smooth(duration: 0.4), value: twice)
    }

    private func text(_ sketch: FenceSketch) -> String {
        let main = sketch.twice
            ? "SELECT a.id, b.id\nFROM e a JOIN e b ON b.criado_em::date = a.criado_em::date\nWHERE a.usuario_id = 42 AND b.usuario_id = 7"
            : "SELECT * FROM e\nWHERE usuario_id = 42"
        return sketch.cte.replacing("(SELECT", with: "(\n  SELECT").replacing("eventos)", with: "eventos\n)") + "\n" + main
    }

    private func rows(_ n: Int) -> String { "\(lang.decimal(Double(n), digits: 0)) \(lang.t("rows", "linhas"))" }

    /// Uma etapa: a barra tem o tamanho das linhas que passam por ela. O filtro fica embaixo da etapa em que age.
    private func stage(_ title: String, _ tint: Color, part: Double?, value: String, detail: String, filtered: Bool?, _ sketch: FenceSketch) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        return VStack(alignment: .leading, spacing: 7) {
            FlowLayout(spacing: 8) {
                FigureNote(title, color: tint)
                Text(value).font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .bold).monospacedDigit()).foregroundStyle(part == nil ? Theme.secondary : Theme.text).fixedSize()
                if !detail.isEmpty { FigureNote(detail) }
            }
            GeometryReader { box in
                Capsule().fill(Theme.fill)
                if let part { Capsule().fill(tint.opacity(0.75)).frame(width: max(box.size.width * part, 5)) }
            }
            .frame(height: 8)
            if let filtered {
                FlowLayout(spacing: 6) {
                    ForEach(Array(sketch.kept.indices), id: \.self) { i in
                        if filtered {
                            RowChip(text: "usuario_id = \([42, 7][i])", tint: RowInk.key, look: .lit).matchedGeometryEffect(id: i, in: filters)
                        } else {
                            RowChip(text: "usuario_id = 42").hidden()
                        }
                    }
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(part == nil ? 0 : 0.06), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(part == nil ? 0.3 : 0.4), style: StrokeStyle(lineWidth: 1, dash: part == nil ? [4, 3] : [])))
        .accessibilityElement(children: .combine)
    }

    private func note(_ reason: FenceSketch.Reason) -> String {
        switch reason {
        case .once: lang.t("One reference and nothing special: the CTE is **inlined**: the filter goes down to the table and the index does the work.", "Uma referência e nada de especial: a CTE é **inlined**: o filtro desce até a tabela e o índice faz o trabalho.")
        case .refused: lang.t("`NOT MATERIALIZED` asks for one copy per reference: each one filters **on its own**, down in the table.", "`NOT MATERIALIZED` pede uma cópia por referência: cada uma filtra **por si**, lá na tabela.")
        case .twice: lang.t("Two references: PostgreSQL computes the CTE once and reads the result twice. **No filter goes in**, because each reference wants a different one.", "Duas referências: o PostgreSQL calcula a CTE uma vez e lê o resultado duas. **Nenhum filtro entra**, porque cada referência quer um.")
        case .asked: lang.t("You asked for the fence: everything is computed and kept, and only then filtered.", "Você pediu a cerca: tudo é calculado e guardado, e só depois filtrado.")
        case .volatile: lang.t("`random()` is volatile: running it more or fewer times would change the result. The fence stays, **even with `NOT MATERIALIZED`**.", "`random()` é volátil: rodá-la mais ou menos vezes mudaria o resultado. A cerca fica, **mesmo com `NOT MATERIALIZED`**.")
        }
    }
}
