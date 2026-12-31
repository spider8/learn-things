import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The fact in the middle and the dimensions the question highlights, with the SQL that comes out of them.
struct StarFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var question = StarQuestion()
    @State private var width: CGFloat = 560

    private var k: CGFloat { scale.figureScale }

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    ForEach(StarQuestion.Dimension.allCases, id: \.self) { dimension in
                        FlagChip(name: dimension.attribute, isOn: Binding { question.by.contains(dimension) } set: { if $0 { question.by.insert(dimension) } else { question.by.remove(dimension) } }, tint: TokenPalette.type)
                    }
                }
                FigurePicker(label: lang.t("What to compute", "O que calcular"), selection: $question.measure, options: StarQuestion.Measure.allCases.map { ($0, $0.sql) })
            }
            star
            Text(verbatim: question.sql + String(repeating: "\n", count: 3 - question.by.count + (question.by.isEmpty ? 1 : 0)))
                .font(.system(size: max(11.5 * k, Theme.minimumSize), design: .monospaced)).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 520 * k, alignment: .leading)
            FlowLayout(spacing: 8) {
                ValueChip(name: "JOIN", value: "\(question.by.count)", tint: TokenPalette.type)
                ValueChip(name: lang.t("rows in the result", "linhas no resultado"), value: "\(question.resultRows)", tint: TokenPalette.identifier)
            }
            FigureNote(note, reserving: Self.notes(lang), lines: .center).frame(maxWidth: 560 * k)
        }
        .animation(.snappy(duration: 0.3), value: question)
    }

    private var star: some View {
        let box = CGSize(width: min(150 * k, (width - 16) / 3), height: 40 * k), fact = CGRect(x: (width - min(330 * k, width)) / 2, y: 78 * k, width: min(330 * k, width), height: 104 * k)
        return ZStack(alignment: .topLeading) {
            ForEach(Array(StarQuestion.Dimension.allCases.enumerated()), id: \.element) { i, dimension in
                let on = question.by.contains(dimension), rect = CGRect(x: CGFloat(i) * (width - box.width) / 2, y: 0, width: box.width, height: box.height)
                Tie(from: CGPoint(x: rect.midX, y: rect.maxY), to: CGPoint(x: fact.minX + fact.width * (CGFloat(i) + 1) / 4, y: fact.minY))
                    .stroke(on ? TokenPalette.type : Theme.hairline, lineWidth: on ? 2.5 : 1)
                VStack(spacing: 1) {
                    Text(verbatim: dimension.table).fontWeight(.semibold)
                    Text(verbatim: dimension.attribute).foregroundStyle(on ? TokenPalette.type : Theme.tertiary)
                }
                .font(.system(size: max(11.5 * k, Theme.minimumSize), design: .monospaced)).lineLimit(1).minimumScaleFactor(0.9)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(TokenPalette.type.opacity(on ? 0.2 : 0.04), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(on ? TokenPalette.type : Theme.hairline))
                .framed(rect)
                .accessibilityElement(children: .combine)
            }
            factCard.framed(fact)
        }
        .frame(maxWidth: 560 * k)
        .frame(height: fact.maxY + 2)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    /// Four real rows of the fact, all from the same order: that's the grain, in view.
    private var factCard: some View {
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous), rows = [("Monitor 27\" 4K", "2255.06"), ("Caixa de som portátil", "505.08"), ("O Programador Pragmático", "146.02"), ("Tapete de yoga", "266.88")]
        return VStack(spacing: 3) {
            Text(verbatim: "fact_sales").font(.system(size: max(12 * k, 11), weight: .semibold, design: .monospaced)).foregroundStyle(TokenPalette.identifier)
            ForEach(rows, id: \.0) { name, revenue in
                HStack(spacing: 6) {
                    Text(verbatim: "171").foregroundStyle(question.measure == .orders ? TokenPalette.identifier : Theme.secondary).fontWeight(question.measure == .orders ? .bold : .regular)
                    Text(verbatim: name).frame(maxWidth: .infinity, alignment: .leading)
                    Text(verbatim: revenue).foregroundStyle(question.measure == .revenue ? TokenPalette.identifier : Theme.secondary).fontWeight(question.measure == .revenue ? .bold : .regular)
                }
                .font(.system(size: max(11 * k, Theme.minimumSize), design: .monospaced)).lineLimit(1).minimumScaleFactor(0.9)
            }
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TokenPalette.identifier.opacity(0.12), in: shape)
        .overlay(shape.strokeBorder(TokenPalette.identifier.opacity(0.7)))
        .accessibilityElement(children: .combine)
    }

    private var note: String {
        let all = Self.notes(lang)
        switch question.measure {
        case .items: return all[0]
        case .orders: return question.by == [.product] ? all[2] : all[1]
        case .revenue: return all[3]
        }
    }
    private static func notes(_ lang: AppLanguage) -> [String] {
        [lang.t("Each thread lit is one `JOIN`, and the shape of the query never changes. `count(*)` counts **items**: 573 in all. Order 171 is already four of them.",
                "Cada fio aceso é um `JOIN`, e a forma da consulta nunca muda. `count(*)` conta **itens**: 573 ao todo. Sozinho, o pedido 171 já vale quatro linhas."),
         lang.t("The 573 rows are only **230 orders**. To count orders in a fact whose grain is the item, you have to ask for the distinct ones.",
                "As 573 linhas são só **230 pedidos**. Para contar pedidos num fato em que a linha é o item, é preciso pedir os distintos."),
         lang.t("Adding up the four categories gives **484**, and there are only 230 orders. Order 171 bought in three categories and counts in all three.",
                "Somar as quatro categorias dá **484**, e só existem 230 pedidos. O pedido 171 comprou em três categorias e conta nas três."),
         lang.t("Revenue belongs to the item and can be added up along any thread. A shipping fee stored here would be the order's, and order 171 would charge it **four times**.",
                "A receita é do item, e pode ser somada por qualquer fio. Um frete guardado aqui seria do pedido, e o pedido 171 o cobraria **quatro vezes**.")]
    }
}
