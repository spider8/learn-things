import LearnCore
import LearnUI
import PieceUI
import SwiftUI

enum QueryReadingsFigures: String, FigureGroup {
    case operatorTree = "operator-tree"
    case nullLogic = "null-truth-table"
    case queryStages = "query-stages"
    case schemaRows = "schema-rows"

    var body: some View {
        switch self {
        case .operatorTree: OperatorTreeFigure()
        case .nullLogic: NullLogicFigure()
        case .queryStages: QueryStagesFigure()
        case .schemaRows: SchemaRowsFigure()
        }
    }
}

/// A junção por hash da figura, um pedido da raiz por vez.
struct JoinSketch {
    struct Order: Equatable { let customer: Int, total: Int }

    /// O que um pedido fez: quantas vezes chamou o `next()` de cada varredura, e a linha que subiu.
    struct Call: Equatable {
        var customerCalls = 0
        var orderCalls = 0
        /// Quantos clientes já tinham saído da varredura antes deste pedido.
        var readBefore = 0
        var read = 0
        /// A posição do pedido de compra que subiu.
        var order: Int?
    }

    static let customers = ["Ana", "Bruno", "Carla"]
    static let orders = [Order(customer: 1, total: 25), Order(customer: 3, total: 40), Order(customer: 1, total: 90)]

    /// O `open()` e depois cada `next()`, até o que devolve nada.
    static let calls: [Call] = {
        var calls = [Call(orderCalls: orders.count + 1)]
        var read = 0
        var matches: [Int] = []
        repeat {
            var call = Call(readBefore: read)
            while matches.isEmpty {
                call.customerCalls += 1
                guard read < customers.count else { break }
                read += 1
                matches = orders.indices.filter { orders[$0].customer == read }
            }
            if !matches.isEmpty { call.order = matches.removeFirst() }
            call.read = read
            calls.append(call)
        } while calls.last?.order != nil
        return calls
    }()

    static func result(_ order: Int) -> String { "\(customers[orders[order].customer - 1]), \(orders[order].total)" }
}

/// A árvore do plano, com o que cada pedido da raiz faz descer e o que sobe em resposta.
private struct OperatorTreeFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureAccent) private var accent
    @State private var step = 0

    private var notes: [String] { [
        lang.t("`open()`: the join reads `orders` to the end and builds its hash table. No row has come out, and `customer` has not been read.",
               "`open()`: a junção lê `orders` até o fim e monta a tabela de hash. Nenhuma linha saiu, e `customer` ainda não foi lida."),
        lang.t("The root asks for a row, the join asks for a customer. Ana has two orders in the table, and the first one goes up.",
               "A raiz pede uma linha, a junção pede um cliente. Ana tem dois pedidos na tabela, e o primeiro sobe."),
        lang.t("Ana's other order was waiting in memory: it goes up, and neither scan is asked for anything.",
               "O outro pedido de Ana esperava na memória: ele sobe, e nenhuma varredura precisa ler mais nada."),
        lang.t("Bruno has no orders, so the join asks for another customer. Carla has one, and it goes up.",
               "Bruno não tem pedidos, então a junção pede mais um cliente. Carla tem um pedido, e ele sobe."),
        lang.t("`customer` has no more rows, so the join has none either, and the root ends the query.",
               "`customer` não tem mais linhas, então a junção também não, e a raiz encerra a consulta."),
    ] }

    var body: some View {
        let call = JoinSketch.calls[step]
        VStack(alignment: .leading, spacing: 12) {
            FigurePicker(label: lang.t("Call", "Chamada"), selection: $step,
                         options: JoinSketch.calls.indices.map { ($0, $0 == 0 ? "open()" : lang.t("next() #\($0)", "\($0)º next()")) })
            FigureNote(notes[step], reserving: notes)
            VStack(spacing: 0) {
                results
                OperatorNode("Project(name, total)")
                link(call)
                OperatorNode("HashJoin(c.id = o.customer)")
                ForkLines(left: call.customerCalls > 0, right: call.orderCalls > 0, tint: accent)
                    .frame(height: 22 * scale.figureScale)
                HStack(spacing: 12) {
                    customers(call)
                    orders(call)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: 560 * scale.figureScale)
            .frame(maxWidth: .infinity)
        }
    }

    /// As linhas que já saíram da raiz; as que faltam guardam o lugar, sem aparecer.
    private var results: some View {
        FlowLayout(spacing: 6) {
            FigureNote(step == 0 ? lang.t("no row out yet", "nenhuma linha saiu ainda") : lang.t("came out:", "saíram:"))
                .padding(.vertical, 4)
            ForEach(1..<(step == 0 ? 1 : JoinSketch.calls.count - 1), id: \.self) { index in
                if let order = JoinSketch.calls[index].order {
                    RowChip(text: JoinSketch.result(order), tint: index == step ? accent : nil)
                        .opacity(index <= step ? 1 : 0)
                        .accessibilityHidden(index > step)
                }
            }
        }
        .fixedSize()
        .padding(.bottom, 8)
    }

    private func link(_ call: JoinSketch.Call) -> some View {
        HStack(spacing: 10) {
            label(step == 0 ? "open()" : "next()", "arrow.down").frame(maxWidth: .infinity, alignment: .trailing)
            accent.frame(width: 2)
            label(call.order.map(JoinSketch.result) ?? lang.t("the end", "fim"), "arrow.up")
                .opacity(step == 0 ? 0 : 1)
                .accessibilityHidden(step == 0)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: 30 * scale.figureScale)
    }

    private func label(_ text: String, _ symbol: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: symbol).accessibilityHidden(true)
            Text(text)
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
        .foregroundStyle(accent)
        .fixedSize()
    }

    private func customers(_ call: JoinSketch.Call) -> some View {
        scan("SCAN customer", lang.t("outside", "lado de fora"), calls: call.customerCalls) {
            Text("id  name").foregroundStyle(Theme.secondary).padding(.leading, 21 * scale.figureScale)
            ForEach(JoinSketch.customers.indices, id: \.self) { i in
                let now = call.readBefore..<call.read ~= i
                HStack(spacing: 7) {
                    Image(systemName: now ? "arrow.up.circle.fill" : i < call.read ? "checkmark.circle" : "circle.dashed")
                        .foregroundStyle(now ? accent : Theme.tertiary)
                        .accessibilityLabel(now ? lang.t("read now", "lida agora") : i < call.read ? lang.t("already read", "já lida") : lang.t("not read yet", "ainda não lida"))
                    Text("\(i + 1)   \(JoinSketch.customers[i])").foregroundStyle(now ? Theme.text : Theme.secondary)
                }
                .fontWeight(now ? .semibold : .regular)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func orders(_ call: JoinSketch.Call) -> some View {
        scan("SCAN orders", lang.t("inside, read once into a hash table", "lado de dentro, lido uma vez para uma tabela de hash"), calls: call.orderCalls) {
            Text("customer → total").foregroundStyle(Theme.secondary)
            ForEach(Array(Set(JoinSketch.orders.map(\.customer))).sorted(), id: \.self) { key in
                HStack(spacing: 6) {
                    Text("\(key)").foregroundStyle(Theme.secondary)
                    FigureArrow()
                    ForEach(JoinSketch.orders.indices.filter { JoinSketch.orders[$0].customer == key }, id: \.self) { i in
                        RowChip(text: "\(JoinSketch.orders[i].total)", tint: i == call.order ? accent : nil)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func scan(_ title: String, _ side: String, calls: Int, @ViewBuilder rows: () -> some View) -> some View {
        FigureTile(tint: PagePalette.color(.tableLeaf)) {
            VStack(alignment: .leading, spacing: 8) {
                FigureTitle(title, mono: true)
                FigureNote(side)
                VStack(alignment: .leading, spacing: 5) { rows() }
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                Spacer(minLength: 0)
                ValueChip(name: "next()", value: "×\(calls)", tint: calls > 0 ? accent : Theme.secondary)
            }
        }
    }
}

private struct OperatorNode: View {
    let title: String

    init(_ title: String) { self.title = title }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        FigureTitle(title, mono: true)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Theme.fill, in: shape)
            .overlay(shape.strokeBorder(Theme.tertiary.opacity(0.6)))
    }
}

private struct RowChip: View {
    @Environment(\.textScale) private var scale
    let text: String
    let tint: Color?

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        Text(text)
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: tint == nil ? .regular : .semibold, design: .monospaced))
            .foregroundStyle(tint ?? Theme.text)
            .fixedSize()
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background((tint ?? Theme.tertiary).opacity(0.14), in: shape)
            .overlay(shape.strokeBorder((tint ?? Theme.tertiary).opacity(0.45)))
    }
}

/// Do operador de cima aos dois de baixo; o lado que foi chamado fica aceso.
private struct ForkLines: View {
    let left: Bool
    let right: Bool
    let tint: Color

    var body: some View {
        ZStack {
            branch(left: true, lit: left)
            branch(left: false, lit: right)
        }
        .accessibilityHidden(true)
    }

    private func branch(left: Bool, lit: Bool) -> some View {
        ForkBranch(left: left)
            .stroke(lit ? tint : Theme.tertiary, style: StrokeStyle(lineWidth: lit ? 2 : 1.5, lineCap: .round, lineJoin: .round, dash: lit ? [] : [3, 4]))
    }
}

private struct ForkBranch: Shape {
    let left: Bool

    func path(in rect: CGRect) -> Path {
        // Dois pontos de afastamento: os dois lados não se cobrem na parte comum.
        let start = rect.midX + (left ? -3 : 3), end = rect.minX + rect.width * (left ? 0.25 : 0.75)
        return Path { path in
            path.move(to: CGPoint(x: start, y: rect.minY + 1))
            path.addLine(to: CGPoint(x: start, y: rect.midY))
            path.addLine(to: CGPoint(x: end, y: rect.midY))
            path.addLine(to: CGPoint(x: end, y: rect.maxY - 1))
        }
    }
}

/// Os três valores de verdade do SQL; nulo é desconhecido.
enum TruthTable {
    static let values: [Bool?] = [true, false, nil]

    static func and(_ a: Bool?, _ b: Bool?) -> Bool? {
        if a == false || b == false { return false }
        return a == nil || b == nil ? nil : true
    }

    static func or(_ a: Bool?, _ b: Bool?) -> Bool? {
        if a == true || b == true { return true }
        return a == nil || b == nil ? nil : false
    }
}

/// AND e OR com os três valores; as casas em que um lado é NULL ficam em destaque.
private struct NullLogicFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            TileGrid(minimum: 260) {
                tile("AND", lang.t("One false side settles it: `false`.", "Um lado falso já decide: `false`."), TruthTable.and)
                tile("OR", lang.t("One true side settles it: `true`.", "Um lado verdadeiro já decide: `true`."), TruthTable.or)
            }
            FigureNote(lang.t("Strong cells have NULL on at least one side. `WHERE` keeps a row only on `true`.",
                              "As casas fortes têm NULL em pelo menos um lado. O `WHERE` só fica com a linha no `true`."))
        }
    }

    private func tile(_ op: String, _ rule: String, _ combine: @escaping (Bool?, Bool?) -> Bool?) -> some View {
        FigureTile {
            VStack(alignment: .leading, spacing: 10) {
                FigureNote(rule, color: Theme.text)
                Grid(horizontalSpacing: 4, verticalSpacing: 4) {
                    GridRow {
                        cell(op, weight: .bold)
                        ForEach(0..<3, id: \.self) { header(TruthTable.values[$0]) }
                    }
                    ForEach(0..<3, id: \.self) { row in
                        let a = TruthTable.values[row]
                        GridRow {
                            header(a)
                            ForEach(0..<3, id: \.self) { column in
                                let b = TruthTable.values[column]
                                answer(combine(a, b), unknown: a == nil || b == nil)
                                    .accessibilityLabel("\(name(a)) \(op) \(name(b)): \(name(combine(a, b)))")
                            }
                        }
                    }
                }
            }
        }
    }

    private func name(_ value: Bool?) -> String { value.map { $0 ? "true" : "false" } ?? "NULL" }

    private func header(_ value: Bool?) -> some View {
        cell(name(value), color: Theme.secondary).accessibilityHidden(true)
    }

    private func answer(_ value: Bool?, unknown: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        let tint = value.map { $0 ? Theme.pass : Theme.fail } ?? Theme.warn
        return cell(name(value), color: unknown ? tint : Theme.secondary, weight: unknown ? .bold : .regular)
            .background(tint.opacity(unknown ? 0.18 : 0.05), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(unknown ? 0.6 : 0.2)))
    }

    private func cell(_ text: String, color: Color = Theme.text, weight: Font.Weight = .semibold) -> some View {
        Text(text)
            .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: weight, design: .monospaced))
            .foregroundStyle(color)
            .fixedSize()
            .frame(maxWidth: .infinity, minHeight: 30 * scale.figureScale)
    }
}

/// A consulta das etapas e o que cada uma devolve.
enum QuerySketch {
    static let table = "CREATE TABLE customer(id INTEGER PRIMARY KEY, name TEXT, city TEXT, age INTEGER) STRICT"
    static let index = "CREATE INDEX customer_age ON customer(age)"
    static let sql = "SELECT name FROM customer WHERE age > 30"
    static let columns = ["id", "name", "city", "age"]
    static let plan = "SEARCH customer USING INDEX customer_age (age>?)"
    static let operators = ["Project(name)", "Filter(age > 30)", "IndexRange(customer_age, low 30)"]
}

/// O texto da consulta e o que cada etapa faz dele; cada nome guarda a sua cor até o fim.
private struct QueryStagesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    private static let tints = ["name": TokenPalette.keyword, "age": TokenPalette.op, "30": TokenPalette.number,
                                "customer": PagePalette.color(.tableLeaf), "customer_age": PagePalette.color(.indexLeaf)]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            code(QuerySketch.sql)
            VStack(alignment: .leading, spacing: 0) {
                stage(1, "Parser", lang.t("turns the text into a tree", "transforma o texto numa árvore")) { syntax }
                stage(2, "Binder", lang.t("replaces each name with its position in the row, from 0", "troca cada nome pela posição na linha, a partir de 0")) { positions }
                stage(3, "Planner", lang.t("decides how to read the table", "decide como ler a tabela")) { code(QuerySketch.plan) }
                stage(4, "Executor", lang.t("pulls the rows, from the bottom up", "puxa as linhas, de baixo para cima"), last: true) { operators }
            }
        }
    }

    private var syntax: some View {
        OutlineTree([
            OutlineNode(0, depth: 0, "select"),
            OutlineNode(1, depth: 1, "column name", note: "items", tint: Self.tints["name"]),
            OutlineNode(2, depth: 1, "customer", note: "from", tint: Self.tints["customer"]),
            OutlineNode(3, depth: 1, "binary >", note: "where"),
            OutlineNode(4, depth: 2, "column age", tint: Self.tints["age"]),
            OutlineNode(5, depth: 2, "literal 30", tint: Self.tints["30"]),
        ])
    }

    private var positions: some View {
        HStack(spacing: 3) {
            ForEach(Array(QuerySketch.columns.enumerated()), id: \.offset) { index, name in
                let tint = Self.tints[name]
                let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
                VStack(spacing: 2) {
                    Text("\(index)")
                        .font(Theme.scaled(16, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
                        .foregroundStyle(tint ?? Theme.secondary)
                    Text(name)
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
                        .foregroundStyle(tint == nil ? Theme.secondary : Theme.text)
                }
                .fixedSize()
                .frame(width: 58 * scale.figureScale)
                .padding(.vertical, 6)
                .background((tint ?? .clear).opacity(0.14), in: shape)
                .overlay(shape.strokeBorder(tint?.opacity(0.55) ?? Theme.hairline))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(lang.t("column \(name), position \(index)", "coluna \(name), posição \(index)"))
            }
        }
    }

    private var operators: some View {
        let notes = [
            lang.t("hands out only the name", "entrega só o nome"),
            lang.t("checks the condition on each row", "confere a condição em cada linha"),
            lang.t("walks the index and looks each row up in the table", "anda no índice e busca cada linha na tabela"),
        ]
        let tints = [Self.tints["name"], Self.tints["age"], Self.tints["customer_age"]]
        return VStack(alignment: .leading, spacing: 4) {
            ForEach(QuerySketch.operators.indices, id: \.self) { i in
                if i > 0 { FigureArrow(symbol: "arrow.up").padding(.leading, 14) }
                let node = chip(FigureTitle(QuerySketch.operators[i], mono: true), tint: tints[i] ?? Theme.tertiary)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 9) {
                        node
                        FigureNote(notes[i]).fixedSize()
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        node
                        FigureNote(notes[i])
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func chip(_ text: some View, tint: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return text
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(tint.opacity(0.14), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(0.5)))
    }

    private func code(_ text: String) -> some View {
        var out = AttributedString(text)
        for word in text.matches(of: /\w+/) {
            guard let tint = Self.tints[String(word.output)], let range = Range(word.range, in: out) else { continue }
            out[range].foregroundColor = tint
        }
        return Text(out)
            .font(Theme.scaled(13, scale: scale, maxFactor: 1.6, weight: .semibold, design: .monospaced))
            .foregroundStyle(Theme.text)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
    }

    private func stage(_ number: Int, _ piece: String, _ note: String, last: Bool = false, @ViewBuilder output: () -> some View) -> some View {
        HStack(alignment: .top, spacing: 12) {
            StageNumber(number: number)
            VStack(alignment: .leading, spacing: 7) {
                FlowLayout(spacing: 8) {
                    FigureTitle(piece)
                    FigureNote(note)
                }
                output()
            }
            .padding(.top, 3)
            .padding(.bottom, last ? 0 : 18)
        }
        .background(alignment: .topLeading) { if !last { StageLine() } }
    }
}

/// Uma linha da sqlite_schema.
struct SchemaSketch: Equatable {
    let type: String
    let name: String
    let table: String
    let root: Int
    let sql: String

    static let rows = [
        SchemaSketch(type: "table", name: "customer", table: "customer", root: 2, sql: QuerySketch.table),
        SchemaSketch(type: "index", name: "customer_age", table: "customer", root: 3, sql: QuerySketch.index),
    ]
}

/// As linhas da sqlite_schema, cada uma apontando para a página onde a árvore dela começa.
private struct SchemaRowsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        VStack(spacing: 8) {
            FigureTile {
                VStack(alignment: .leading, spacing: 10) {
                    FlowLayout(spacing: 8) {
                        FigureTitle(lang.t("Page 1", "Página 1"))
                        FigureNote(lang.t("the `sqlite_schema` table, one row per table or index", "a tabela `sqlite_schema`, uma linha por tabela ou índice"))
                    }
                    TileGrid(minimum: 270) { ForEach(SchemaSketch.rows, id: \.name, content: record) }
                }
            }
            HStack(spacing: 6) {
                FigureArrow(symbol: "arrow.down")
                FigureNote("`rootpage`")
            }
            TileGrid(minimum: 270) { ForEach(SchemaSketch.rows, id: \.name, content: page) }
        }
    }

    private func tint(_ name: String) -> Color { PagePalette.color(name == "customer" ? .tableLeaf : .indexLeaf) }

    private func record(_ row: SchemaSketch) -> some View {
        FigureTile {
            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 12, verticalSpacing: 7) {
                field("type", "'\(row.type)'")
                field("name", "'\(row.name)'", tint(row.name))
                field("tbl_name", "'\(row.table)'", tint(row.table))
                field("rootpage", "\(row.root)", tint(row.name))
                field("sql", "'\(row.sql)'")
            }
        }
    }

    private func field(_ name: String, _ value: String, _ color: Color? = nil) -> some View {
        GridRow {
            Text(name).foregroundStyle(Theme.secondary).fixedSize()
            Text(value)
                .foregroundStyle(color ?? Theme.text)
                .fontWeight(color == nil ? .regular : .semibold)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced))
        .accessibilityElement(children: .combine)
    }

    private func page(_ row: SchemaSketch) -> some View {
        FigureTile(tint: tint(row.name)) {
            FlowLayout(spacing: 8) {
                FigureTitle(lang.t("Page \(row.root)", "Página \(row.root)"))
                FigureNote(lang.t("the tree of `\(row.name)` starts here", "a árvore de `\(row.name)` começa aqui"))
            }
        }
    }
}
