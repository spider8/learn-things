import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The catalog and the feed side by side. Rows are linked by sku, fall into three groups, and each
/// MERGE clause takes care of its own.
struct MergeMatchFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var missing = MergeSketch.Missing.disable
    @State private var skipFirst = false

    var body: some View {
        let sketch = MergeSketch(missing: missing, skipFirst: skipFirst)
        VStack(spacing: 14) {
            FlowLayout(spacing: 14) {
                FigureMenu("WHEN NOT MATCHED BY SOURCE", selection: $missing, options: [(.disable, lang.t("disable", "desativar")), (.delete, "DELETE"), (.nothing, lang.t("leave the clause out", "não escrever a cláusula"))])
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            FigureCheck(lang.t("`DO NOTHING` before the clause with a condition", "`DO NOTHING` antes da cláusula com condição"), isOn: $skipFirst)
                .frame(maxWidth: .infinity, alignment: .leading)
            if skipFirst {
                QueryLines(sketch.sql, lit: [2], tint: RowInk.dropped)
                FigureNote(lang.t("The command **doesn't even run**: \(MergeSketch.unreachable), *unreachable WHEN clause specified after unconditional WHEN clause*. The first clause that fits wins, and the one without a condition fits every match.", "O comando **nem roda**: \(MergeSketch.unreachable), *unreachable WHEN clause specified after unconditional WHEN clause*. Vale a primeira cláusula que serve, e a que não tem condição serve para todo par."), lines: .center)
                    .frame(maxWidth: 560)
            } else {
                FigureSteps(notes: (0...6).map(note), pace: .milliseconds(2600)) { step in
                    SideBySide(minimum: 660, spacing: 16, alignment: .center) {
                        board(sketch, step).frame(maxWidth: 344 * scale.figureScale)
                        QueryLines(sketch.sql, lit: step == 0 ? [] : [step], tint: tint(step))
                    }
                }
                .id(missing)
            }
        }
    }

    private func tint(_ part: Int) -> Color {
        switch part {
        case 2: RowInk.work
        case 3: Theme.secondary
        case 4: RowInk.kept
        case 5: missing == .delete ? RowInk.dropped : RowInk.key
        default: RowInk.left
        }
    }

    // MARK: - The board

    /// The place of each row and each title, from top to bottom, with the rows in groups.
    private static let order: [(group: MergeSketch.Group?, sku: Int?)] = MergeSketch.Group.allCases.flatMap { group in
        [(group, nil)] + MergeSketch.skus.filter { MergeSketch.group($0) == group }.map { (nil, $0) }
    }

    private func board(_ sketch: MergeSketch, _ step: Int) -> some View {
        let s = scale.figureScale, height = 25 * s, gap = 8 * s
        let feed = MergeSketch.feed.keys.sorted()
        return GeometryReader { box in
            let width = (box.size.width - 2 * gap) / 3
            let place = { (sku: Int, column: Int) -> CGPoint in
                let row = step == 0 ? (column == 0 ? sku - 1 : feed.firstIndex(of: sku)!) : Self.order.firstIndex { $0.sku == sku }!
                return CGPoint(x: (CGFloat(column) + 0.5) * width + CGFloat(column) * gap, y: (CGFloat(row) + 1.5) * height)
            }
            ZStack(alignment: .topLeading) {
                ForEach(0..<3, id: \.self) { i in
                    FigureTitle(["catalog", "feed", step == 6 ? "merge_action()" : lang.t("after", "depois")][i], color: [RowInk.left, RowInk.right, Theme.text][i], mono: i != 2 || step == 6)
                        .fixedSize()
                        .position(x: (CGFloat(i) + 0.5) * width + CGFloat(i) * gap, y: height / 2)
                }
                ForEach(MergeSketch.Group.allCases, id: \.self) { group in
                    let row = Self.order.firstIndex { $0.group == group }!
                    FigureNote(name(group), color: Theme.text)
                        .fixedSize()
                        .frame(width: box.size.width, alignment: .leading)
                        .position(x: box.size.width / 2, y: (CGFloat(row) + 1.5) * height + 2 * s)
                        .opacity(step == 0 ? 0 : 1)
                }
                ForEach(MergeSketch.skus, id: \.self) { sku in
                    let clause = sketch.clause(sku), turn = clause.map { $0.rawValue == step } ?? false
                    let paired = step == 1 && MergeSketch.group(sku) == .matched
                    if let price = MergeSketch.catalog[sku] {
                        cell("\(sku) · \(lang.cents(Double(price)))", RowInk.left, turn || paired ? .lit : .idle, width).position(place(sku, 0))
                    }
                    if let price = MergeSketch.feed[sku] {
                        cell("\(sku) · \(lang.cents(Double(price)))", RowInk.right, turn || paired ? .lit : .idle, width).position(place(sku, 1))
                    }
                    if step > 1 {
                        after(sketch, sku, step, width).position(place(sku, 2))
                    }
                }
            }
        }
        .frame(height: CGFloat(Self.order.count + 1) * height)
    }

    private func cell(_ text: String, _ tint: Color, _ look: RowLook, _ width: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return Text(text)
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: look == .lit ? .bold : .medium).monospacedDigit())
            .strikethrough(look == .gone)
            .foregroundStyle(look == .lit ? tint : Theme.text)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .frame(width: width, height: 21 * scale.figureScale)
            .background(tint.opacity(look == .lit ? 0.24 : look == .idle ? 0.1 : 0.03), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(look == .lit ? 0.85 : 0.35), style: StrokeStyle(lineWidth: look == .lit ? 1.5 : 1, dash: look == .gone ? [3, 3] : [])))
            .opacity(look == .faded ? 0.5 : 1)
    }

    /// What the row became, from its clause's step on. On the last one, what RETURNING says.
    @ViewBuilder private func after(_ sketch: MergeSketch, _ sku: Int, _ step: Int, _ width: CGFloat) -> some View {
        let clause = sketch.clause(sku), part = clause?.rawValue ?? 5
        if step == 6 {
            let action = sketch.action(sku)
            cell(action ?? lang.t("not returned", "não sai"), action == nil ? Theme.secondary : tint(part), action == nil ? .faded : .lit, width)
        } else if step >= part {
            let look: RowLook = step == part ? .lit : .idle
            switch clause {
            case .update, .insert: cell(lang.cents(Double(MergeSketch.feed[sku]!)), tint(part), look, width)
            case .missing where missing == .delete: cell(lang.t("deleted", "apagada"), tint(part), .gone, width)
            case .missing: cell(lang.t("inactive", "inativa"), tint(part), look, width)
            case .skip, nil: cell(lang.t("unchanged", "fica igual"), Theme.secondary, .faded, width)
            }
        }
    }

    private func name(_ group: MergeSketch.Group) -> String {
        switch group {
        case .matched: lang.t("**matched**", "**casou**")
        case .sourceOnly: lang.t("**only in the feed** (source)", "**só no feed** (origem)")
        case .targetOnly: lang.t("**only in the catalog** (target)", "**só no catálogo** (alvo)")
        }
    }

    private func note(_ step: Int) -> String {
        switch step {
        case 0: lang.t("The catalog has 10 products; the supplier's feed has 6. Each box has the sku and the price.", "O catálogo tem 10 produtos; o feed do fornecedor, 6. Cada caixa traz o sku e o preço.")
        case 1: lang.t("`ON f.sku = c.sku` pairs the rows. It works like a `FULL JOIN`: whoever has no pair stays, on its side.", "O `ON f.sku = c.sku` forma os pares. Funciona como um `FULL JOIN`: quem não tem par continua, do seu lado.")
        case 2: lang.t("Among the four pairs, 2 and 5 changed price: **the first clause takes them**.", "Dos quatro pares, o 2 e o 5 mudaram de preço: **a primeira cláusula os pega**.")
        case 3: lang.t("1 and 3 did not fit the condition and fall to the next `WHEN MATCHED`, which does nothing.", "O 1 e o 3 não serviram na condição e caem no `WHEN MATCHED` seguinte, que não faz nada.")
        case 4: lang.t("11 and 12 are only in the feed: there is no row to change, only to insert.", "O 11 e o 12 só existem no feed: não há linha para mudar, só para inserir.")
        case 5:
            switch missing {
            case .disable: lang.t("Six products left the feed. This clause **looks at the target**, and disables them.", "Seis produtos sumiram do feed. Esta cláusula **olha para o alvo**, e os desativa.")
            case .delete: lang.t("Six products left the feed. With `DELETE`, a feed that arrives incomplete **erases the catalog**.", "Seis produtos sumiram do feed. Com `DELETE`, um feed que chega pela metade **apaga o catálogo**.")
            case .nothing: lang.t("Without the clause, nobody takes care of the six products that left the feed. They stay as they were.", "Sem a cláusula, ninguém cuida dos seis produtos que sumiram do feed. Eles ficam como estavam.")
            }
        default:
            missing == .nothing
                ? lang.t("**4 rows** come out: 2 `UPDATE` and 2 `INSERT`. Whoever was not touched does not appear.", "Saem **4 linhas**: 2 `UPDATE` e 2 `INSERT`. Quem não foi tocado não aparece.")
                : missing == .delete
                    ? lang.t("**10 rows** come out: 2 `UPDATE`, 2 `INSERT` and 6 `DELETE`. 1 and 3 do not appear.", "Saem **10 linhas**: 2 `UPDATE`, 2 `INSERT` e 6 `DELETE`. O 1 e o 3 não aparecem.")
                    : lang.t("**10 rows** come out: 8 `UPDATE` and 2 `INSERT`. 1 and 3 do not appear.", "Saem **10 linhas**: 8 `UPDATE` e 2 `INSERT`. O 1 e o 3 não aparecem.")
        }
    }
}
