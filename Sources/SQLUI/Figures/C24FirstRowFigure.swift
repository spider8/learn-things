import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The plan laid out vertically and how much of the table each one reads before releasing the first row.
struct FirstRowFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var plan = FirstRow.sort

    private var k: CGFloat { scale.figureScale }

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Plan", "Plano"), selection: $plan, options: [
                (.index, "ORDER BY id"), (.incremental, "ORDER BY cust_id, value"), (.loop, lang.t("JOIN with cust", "JOIN com cust")), (.aggregate, "GROUP BY created"), (.sort, "ORDER BY value"),
            ])
            VStack(spacing: 0) {
                let nodes = Array(plan.nodes.enumerated())
                ForEach(nodes, id: \.offset) { i, item in
                    node(item.name, holds: item.holds)
                    if i < nodes.count - 1 { Image(systemName: "arrow.up").font(.system(size: 11 * k, weight: .bold)).foregroundStyle(Theme.secondary).frame(height: 22 * k).accessibilityHidden(true) }
                }
                if nodes.count == 2 { Color.clear.frame(height: 58 * k) }
            }
            .frame(maxWidth: 300 * k)
            VStack(alignment: .leading, spacing: 4) {
                Text(lang.t("of the 200,000 rows of ped, read until the first one comes out", "das 200.000 linhas de ped, lidas até sair a primeira"))
                    .font(.system(size: max(11.5 * k, Theme.minimumSize))).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                GeometryReader { space in
                    RoundedRectangle(cornerRadius: 3).fill(TokenPalette.identifier.opacity(0.8))
                        .frame(width: max(space.size.width * CGFloat(min(plan.rowsRead, FirstRow.tableRows)) / CGFloat(FirstRow.tableRows), 2))
                }
                .frame(height: 14 * k)
                .background(Theme.hairline.opacity(0.6), in: RoundedRectangle(cornerRadius: 3))
                .accessibilityHidden(true)
            }
            .frame(maxWidth: 460 * k)
            FlowLayout(spacing: 8) {
                ValueChip(name: lang.t("rows read", "linhas lidas"), value: plan == .loop ? "10 + 1" : Numbers.integer(plan.rowsRead, language: lang), tint: TokenPalette.identifier)
                ValueChip(name: lang.t("pages", "páginas"), value: Numbers.integer(plan.pages, language: lang), tint: Theme.warn)
            }
            FigureNote(note, reserving: FirstRow.allCases.map { Self.note($0, lang) }, lines: .center).frame(maxWidth: 560 * k)
        }
        .animation(.snappy(duration: 0.3), value: plan)
    }

    private func node(_ name: String, holds: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous), tint = holds ? Theme.warn : Theme.secondary
        // The tank fills up to what it had to gather: everything, or a handful of rows.
        let full: CGFloat = holds ? (plan == .incremental ? 0.12 : 1) : 0
        return HStack {
            Text(verbatim: name).fontWeight(.semibold)
            Spacer(minLength: 6)
            if holds { Text(lang.t("holds \(Numbers.integer(plan.rowsRead, language: lang))", "junta \(Numbers.integer(plan.rowsRead, language: lang))")).foregroundStyle(tint) }
        }
        .font(.system(size: max(12.5 * k, 11), design: .monospaced))
        .padding(.horizontal, 10).frame(height: 36 * k)
        .background(alignment: .bottom) { GeometryReader { space in tint.opacity(0.28).frame(height: space.size.height * full).frame(maxHeight: .infinity, alignment: .bottom) } }
        .clipShape(shape)
        .overlay(shape.strokeBorder(tint.opacity(holds ? 0.9 : 0.4), lineWidth: holds ? 1.5 : 1))
        .accessibilityElement(children: .combine)
    }

    private var note: String { Self.note(plan, lang) }
    private static func note(_ plan: FirstRow, _ lang: AppLanguage) -> String {
        switch plan {
        case .index: lang.t("The index already delivers in order. The first row goes straight up, and reading stops there.", "O índice já entrega em ordem. A primeira linha sobe direto, e a leitura para ali.")
        case .incremental: lang.t("The index gives the order of `cust_id`. Only the rows of the first customer have to be **held** to sort by `value`: 12, plus one to see that the group ended.",
                                  "O índice dá a ordem de `cust_id`. Só as linhas do primeiro cliente precisam ser **juntadas** para ordenar por `value`: 12, mais uma para ver que o grupo acabou.")
        case .loop: lang.t("It looked at 10 customers until the first premium one, and at one order of theirs. No node holds anything.", "Ele olhou 10 clientes até o primeiro premium, e um pedido dele. Nenhum nó junta nada.")
        case .aggregate: lang.t("The last row of the table may belong to the first group. The `HashAggregate` can only release anything **at the end**, even with `LIMIT 1`.", "A última linha da tabela pode ser do primeiro grupo. O `HashAggregate` só pode soltar alguma coisa **no fim**, mesmo com `LIMIT 1`.")
        case .sort: lang.t("The smallest `value` may be in the last row. The `Sort` reads the **whole table** to hand over one row.", "O menor `value` pode estar na última linha. O `Sort` lê a **tabela inteira** para entregar uma linha.")
        }
    }
}
