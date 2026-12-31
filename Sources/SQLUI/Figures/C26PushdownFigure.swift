import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The filter from outside the view: it gets past the view's operator, or stays on top.
struct PushdownFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var story = ViewPushdown.groupKey

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("View and filter", "View e filtro"), selection: $story, options: [
                (.join, lang.t("join, filter by customer", "junção, filtro por cliente")), (.groupKey, lang.t("GROUP BY, filter by customer", "GROUP BY, filtro por cliente")),
                (.groupTotal, lang.t("GROUP BY, filter by total", "GROUP BY, filtro pelo total")), (.windowKey, lang.t("window, filter by customer", "janela, filtro por cliente")),
                (.windowDate, lang.t("window, filter by date", "janela, filtro por data")), (.distinctOn, lang.t("DISTINCT ON, filter by store", "DISTINCT ON, filtro por loja")),
                (.limit, lang.t("LIMIT, filter by customer", "LIMIT, filtro por cliente")),
            ])
            FigureSteps(notes: [start, decision, outcome], pace: .milliseconds(3400)) { step in PushdownTower(story: story, step: step) }
                .id(story)
        }
    }

    private var start: String {
        lang.t("Whoever queries the view writes `WHERE \(story.filter)` outside it. The planner tries to take the filter down, closer to the table.",
               "Quem consulta a view escreve `WHERE \(story.filter)` do lado de fora. O planner tenta descer o filtro para perto da tabela.")
    }

    private var decision: String {
        switch story {
        case .join: lang.t("The filter only looks at a column of `sales`. Removing the row before or after the join gives the same result, and it **goes down**.",
                           "O filtro só olha uma coluna de `sales`. Tirar a linha antes ou depois da junção dá no mesmo, e ele **desce**.")
        case .groupKey: lang.t("The filter removes **whole groups**. The sums of the other customers don't change, and it goes down.", "O filtro tira **grupos inteiros**. As somas dos outros clientes não mudam, e ele desce.")
        case .groupTotal: lang.t("The total doesn't exist before the sum. The filter **has to wait** for the aggregate.", "O total não existe antes da soma. O filtro **tem de esperar** o agregado.")
        case .windowKey: lang.t("The filter removes whole partitions. The numbering of the ones that stay is the same, and it goes down.", "O filtro tira partições inteiras. A numeração das que ficam é a mesma, e ele desce.")
        case .windowDate: lang.t("With `sold_at < '2025-12-01'`, customer 42 would lose their two most recent sales. The ones numbered 3, 4 and 5 would become 1, 2 and 3. As it would **change the numbering**, no filter by date goes down.",
                                 "Com `sold_at < '2025-12-01'`, o cliente 42 perderia as duas vendas mais recentes. As de número 3, 4 e 5 virariam 1, 2 e 3. Como **mudaria a numeração**, nenhum filtro por data desce.")
        case .distinctOn: lang.t("The view keeps each customer's last sale. Filtering before would keep the last sale **in store 3**, and 4,015 customers have one. It's another question.",
                                 "A view guarda a última venda de cada cliente. Filtrar antes guardaria a última venda **na loja 3**, e 4.015 clientes têm uma. É outra pergunta.")
        case .limit: lang.t("Going down would give the 1,000 most recent sales **of customer 42**, and all 16 would come. The view asks for the 1,000 most recent of the store chain.",
                            "Descer daria as 1.000 vendas mais recentes **do cliente 42**, e viriam as 16. A view pede as 1.000 mais recentes de todas.")
        }
    }

    private var outcome: String {
        let read = Numbers.integer(story.rowsRead, language: lang), out = Numbers.integer(story.rowsOut, language: lang)
        return story.goesDown
            ? lang.t("The filter became a search in the index, and only **\(read) rows** left the table. The view cost nothing.", "O filtro virou uma busca no índice, e só **\(read) linhas** saíram da tabela. A view não custou nada.")
            : lang.t("The table delivered **\(read) rows**, and the filter was applied at the end: \(story.rowsOut == 1 ? "1 row is" : "\(out) are") left.", "A tabela entregou **\(read) linhas**, e o filtro foi aplicado no fim: \(story.rowsOut == 1 ? "sobra 1" : "sobram \(out)").")
    }
}

private struct PushdownTower: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var width: CGFloat = 520
    let story: ViewPushdown
    let step: Int

    private var k: CGFloat { scale.figureScale }

    var body: some View {
        let box = 40 * k, chip = 28 * k, gap = 50 * k, wide = min(width, 330 * k), left = (width - wide) / 2
        let operation = box + gap, table = operation + box + gap
        let down = story.goesDown && step >= 1
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 9, style: .continuous).fill(TokenPalette.keyword.opacity(0.07))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(TokenPalette.keyword.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                .overlay(alignment: .bottomTrailing) {
                    Text(lang.t("inside the view", "dentro da view")).font(.system(size: max(11 * k, Theme.minimumSize), weight: .semibold)).foregroundStyle(TokenPalette.keyword).padding(7)
                }
                .framed(CGRect(x: left - 10 * k, y: operation - 9 * k, width: wide + 20 * k, height: table + box - operation + 34 * k))
            Path { path in
                path.move(to: CGPoint(x: width / 2, y: box)); path.addLine(to: CGPoint(x: width / 2, y: table))
            }
            .stroke(Theme.hairline, lineWidth: 2)
            floor(lang.t("result", "resultado"), step == 2 ? story.rowsOut : nil, Theme.pass).framed(CGRect(x: left, y: 0, width: wide, height: box))
            floor(story.operation, step == 2 ? story.rowsComputed : nil, TokenPalette.keyword).framed(CGRect(x: left, y: operation, width: wide, height: box))
            floor("sales", step == 2 ? story.rowsRead : nil, TokenPalette.type).framed(CGRect(x: left, y: table, width: wide, height: box))
            filter(blocked: !story.goesDown && step >= 1).framed(CGRect(x: left + 16 * k, y: (down ? operation : 0) + box + (gap - chip) / 2 - (down ? 0 : 4 * k), width: wide - 32 * k, height: chip))
        }
        .frame(maxWidth: 520 * k)
        .frame(height: table + box + 28 * k)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private func floor(_ name: String, _ rows: Int?, _ tint: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        return HStack(spacing: 8) {
            Text(verbatim: name).font(.system(size: max(12 * k, 11), weight: .semibold, design: .monospaced)).lineLimit(1).minimumScaleFactor(0.9)
            Spacer(minLength: 4)
            if let rows {
                Text(verbatim: Numbers.integer(rows, language: lang) + (rows == 1 ? lang.t(" row", " linha") : lang.t(" rows", " linhas")))
                    .font(.system(size: max(11.5 * k, Theme.minimumSize), weight: .semibold).monospacedDigit()).foregroundStyle(tint).fixedSize()
            }
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.panel, in: shape)
        .background(tint.opacity(0.14), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(0.6)))
        .accessibilityElement(children: .combine)
    }

    private func filter(blocked: Bool) -> some View {
        let tint = blocked ? Theme.fail : step >= 1 ? Theme.pass : Theme.warn, shape = RoundedRectangle(cornerRadius: 12 * k, style: .continuous)
        return HStack(spacing: 5) {
            Image(systemName: blocked ? "hand.raised.fill" : "line.3.horizontal.decrease").foregroundStyle(tint)
            Text(verbatim: story.filter).lineLimit(1).minimumScaleFactor(0.9)
        }
        .font(.system(size: max(12 * k, 11), weight: .semibold, design: .monospaced))
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.panel, in: shape)
        .background(tint.opacity(0.2), in: shape)
        .overlay(shape.strokeBorder(tint, lineWidth: 1.5))
        .accessibilityElement(children: .combine)
    }
}
