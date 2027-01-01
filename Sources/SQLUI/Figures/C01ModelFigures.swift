import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Chapter 1: the relational model.
enum C01ModelFigures: String, FigureGroup {
    case anatomy = "relation-anatomy"
    case firstPlan = "first-plan"
    case division = "relational-division"
    case truth = "three-valued-logic"
    case notIn = "not-in-with-null"

    var body: some View {
        switch self {
        case .anatomy: RelationAnatomyFigure()
        case .firstPlan: FirstPlanFigure()
        case .division: DivisionFigure()
        case .truth: TruthFigure()
        case .notIn: AbsenceFigure()
        }
    }
}

// MARK: Three-valued logic

/// The operator's table on the left, and on the right the worlds in which each NULL becomes TRUE
/// and becomes FALSE.
private struct TruthFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var operation = TruthSketch.Operation.and
    @State private var a = Truth.no
    @State private var b = Truth.unknown

    var body: some View {
        let sketch = TruthSketch(operation, a, b)
        VStack(spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) { pickers }
                VStack(spacing: 8) { pickers }
            }
            SideBySide(minimum: 600, spacing: 28) {
                table(sketch)
                worlds(sketch)
            }
            .frame(maxWidth: 640 * scale.figureScale)
            TileGrid(minimum: 240) {
                GateTile(title: "WHERE", rule: lang.t("lets only TRUE through", "só deixa passar TRUE"),
                         verdict: sketch.result.isAdmittedByWhere ? lang.t("the row comes out", "a linha sai no resultado") : lang.t("the row is dropped", "a linha é descartada"),
                         passes: sketch.result.isAdmittedByWhere)
                GateTile(title: "CHECK", rule: lang.t("stops only FALSE", "só barra FALSE"),
                         verdict: sketch.result.isAdmittedByCheck ? lang.t("the row is stored", "a linha é gravada") : lang.t("error, nothing is stored", "erro, nada é gravado"),
                         passes: sketch.result.isAdmittedByCheck)
            }
        }
        .animation(.smooth(duration: 0.25), value: operation)
        .animation(.smooth(duration: 0.25), value: a)
        .animation(.smooth(duration: 0.25), value: b)
    }

    @ViewBuilder private var pickers: some View {
        named("a") { FigurePicker(label: "a", selection: $a, options: Truth.allCases.map { ($0, $0.rawValue) }) }
        FigurePicker(label: lang.t("Operator", "Operador"), selection: $operation, options: [(.and, "AND"), (.or, "OR"), (.not, "NOT a")])
        named("b") { FigurePicker(label: "b", selection: $b, options: Truth.allCases.map { ($0, $0.rawValue) }) }
            .disabled(operation == .not)
            .opacity(operation == .not ? 0.4 : 1)
    }

    private func named(_ name: String, @ViewBuilder picker: () -> some View) -> some View {
        HStack(spacing: 6) {
            FigureTitle(name, color: name == "a" ? RowInk.left : RowInk.right, mono: true)
            picker()
        }
    }

    // MARK: The truth table

    private func table(_ sketch: TruthSketch) -> some View {
        let columns: [Truth?] = operation == .not ? [nil] : Truth.allCases
        return VStack(spacing: 8) {
            FigureTitle(lang.t("The truth table", "A tabela-verdade"))
            Grid(horizontalSpacing: 5, verticalSpacing: 5) {
                GridRow {
                    head(operation == .not ? "a" : "a  \\  b", tint: Theme.secondary)
                    ForEach(columns, id: \.self) { head($0?.rawValue ?? "NOT a", tint: $0 == b || operation == .not ? RowInk.right : Theme.secondary) }
                }
                ForEach(Truth.allCases, id: \.self) { x in
                    GridRow {
                        head(x.rawValue, tint: x == a ? RowInk.left : Theme.secondary)
                        ForEach(columns, id: \.self) { y in
                            let value = TruthSketch(operation, x, y ?? .yes).result
                            let on = x == a && (y == nil || y == b)
                            Button { a = x; if let y { b = y } } label: { TruthBox(value: value, look: on ? .lit : .idle).contentShape(.rect) }
                                .buttonStyle(.plain)
                                .accessibilityLabel((y.map { "\(x.rawValue) \(operation.rawValue) \($0.rawValue)" } ?? "NOT \(x.rawValue)") + ": \(value.rawValue)")
                                .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                }
            }
        }
        .fixedSize()
        .frame(maxWidth: .infinity)
    }

    private func head(_ text: String, tint: Color) -> some View {
        Text(text)
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
            .foregroundStyle(tint)
            .fixedSize()
            .frame(minWidth: 52 * scale.figureScale, minHeight: 22 * scale.figureScale)
    }

    // MARK: The worlds

    private func worlds(_ sketch: TruthSketch) -> some View {
        let count = sketch.worlds.count
        return VStack(spacing: 8) {
            FigureTitle(lang.t("The possible worlds", "Os mundos possíveis"))
            // Room for four rows is reserved: with two NULLs there are four worlds.
            ZStack(alignment: .top) {
                VStack(spacing: 5) {
                    ForEach(0..<4, id: \.self) { _ in TruthBox(value: .yes) }
                    TruthBox(value: .yes, size: 15).padding(.top, 5)
                }
                .hidden()
                .accessibilityHidden(true)
                VStack(spacing: 5) {
                    ForEach(sketch.worlds, id: \.self) { line($0).transition(.opacity) }
                    HStack(spacing: 8) {
                        FigureNote(agreement(sketch, count), color: Theme.text).fixedSize()
                        TruthBox(value: sketch.result, look: .lit, size: 15)
                    }
                    .padding(.top, 5)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func agreement(_ sketch: TruthSketch, _ count: Int) -> String {
        count == 1 ? lang.t("nothing is unknown:", "nada é desconhecido:")
            : sketch.result == .unknown ? lang.t("the worlds disagree:", "os mundos discordam:") : lang.t("every world agrees:", "todos concordam:")
    }

    private func line(_ world: TruthSketch.World) -> some View {
        HStack(spacing: 7) {
            if operation == .not { word("NOT") }
            value(world.a, was: a)
            if operation != .not {
                word(operation.rawValue)
                value(world.b, was: b)
            }
            word("=")
            TruthBox(value: Truth(world.result), look: .lit)
        }
        .accessibilityElement(children: .combine)
    }

    /// A value that stood in for a NULL gets a dashed border: it's an assumption.
    private func value(_ value: Bool, was original: Truth) -> some View {
        TruthBox(value: Truth(value), look: original == .unknown ? .idle : .faded)
            .overlay {
                if original == .unknown {
                    RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous).strokeBorder(RowInk.null, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                }
            }
    }

    private func word(_ text: String) -> some View {
        Text(text).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced)).foregroundStyle(Theme.secondary).fixedSize()
    }
}

// MARK: NOT IN com NULL

/// An outer row against each value of the subquery, and the `WHERE` door at the end.
private struct AbsenceFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var way = AbsenceSketch.Way.notIn
    @State private var id = 3
    @State private var withoutNull = false

    private struct Choice: Hashable { let way: AbsenceSketch.Way, id: Int, withoutNull: Bool }

    var body: some View {
        let people = AbsenceSketch.customers.filter { !withoutNull || $0.referredBy != nil }
        let sketch = AbsenceSketch(way, list: people.map(\.referredBy))
        VStack(spacing: 14) {
            FlowLayout(spacing: 14) {
                FigurePicker(label: lang.t("Query", "Consulta"), selection: $way, options: AbsenceSketch.Way.allCases.map { ($0, $0.rawValue) })
                HStack(spacing: 6) {
                    FigureTitle("id", color: RowInk.left, mono: true)
                    FigurePicker(label: "id", selection: $id, options: AbsenceSketch.customers.map { ($0.id, "\($0.id)") })
                }
            }
            FigureCheck(lang.t("remove the NULLs from the subquery", "tirar os NULL da subconsulta"), isOn: $withoutNull)
            FigureSteps(notes: (0..<steps).map { note(sketch, $0) }, pace: .milliseconds(2400)) { step in
                VStack(spacing: 14) {
                    SideBySide(minimum: 640, spacing: 20, alignment: .center) {
                        QueryLines(query, lit: step == steps - 1 ? [1] : [2])
                        comparisons(sketch, people, step)
                    }
                    score(sketch, step)
                }
            }
            .id(Choice(way: way, id: id, withoutNull: withoutNull))
        }
    }

    private let steps = 4

    private var query: [(part: Int?, text: String)] {
        var lines: [(part: Int?, text: String)]
        if way == .notIn {
            lines = [(1, "SELECT id FROM customers"), (1, "WHERE id NOT IN ("), (2, "      SELECT referred_by"), (2, "      FROM customers")]
            if withoutNull { lines.append((2, "      WHERE referred_by IS NOT NULL")) }
        } else {
            lines = [(1, "SELECT c.id FROM customers c"), (1, "WHERE NOT EXISTS ("), (2, "      SELECT 1 FROM customers x"), (2, "      WHERE x.referred_by = c.id")]
            if withoutNull { lines.append((2, "        AND x.referred_by IS NOT NULL")) }
        }
        return lines + [(1, ")")]
    }

    private func comparisons(_ sketch: AbsenceSketch, _ people: [(id: Int, name: String, referredBy: Int?)], _ step: Int) -> some View {
        let tests = sketch.tests(id), looked = sketch.looked(id)
        return VStack(spacing: 8) {
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 5) {
                GridRow {
                    FigureNote("referred_by").gridCellColumns(1).fixedSize()
                    FigureNote(lang.t("the test", "o teste")).fixedSize()
                    FigureNote(lang.t("gives", "dá")).fixedSize()
                }
                ForEach(people.indices, id: \.self) { i in
                    let value = people[i].referredBy.map { "\($0)" } ?? "NULL"
                    let seen = i < looked
                    GridRow {
                        ValueBox(text: value, tint: people[i].referredBy == nil ? RowInk.null : RowInk.right, width: 48, height: 25, size: 13)
                        Text(way == .notIn ? "\(id) <> \(value)" : "\(value) = \(id)")
                            .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced))
                            .foregroundStyle(Theme.text)
                            .fixedSize()
                            .opacity(step >= 1 ? (seen ? 1 : 0.35) : 0)
                        if seen {
                            TruthBox(value: tests[i], look: step >= 2 ? .lit : .idle).opacity(step >= 2 ? 1 : 0)
                        } else {
                            FigureNote(lang.t("not read", "não lida")).opacity(step >= 2 ? 1 : 0)
                        }
                    }
                }
            }
            HStack(spacing: 8) {
                FigureNote(way == .notIn ? lang.t("joined by AND:", "juntos pelo AND:") : lang.t("is no row TRUE?", "nenhuma deu TRUE?"), color: Theme.text).fixedSize()
                TruthBox(value: sketch.result(id), look: .lit, size: 15)
            }
            .opacity(step >= 3 ? 1 : 0)
        }
        .fixedSize()
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(zip(people, tests).map { "\(id) \(way == .notIn ? "<>" : "=") \($0.referredBy.map { "\($0)" } ?? "NULL"): \($1.rawValue)" }.joined(separator: "; "))
    }

    /// The five rows of `customers`: the ones `WHERE` let through turn green.
    private func score(_ sketch: AbsenceSketch, _ step: Int) -> some View {
        let done = step == steps - 1
        let passed = AbsenceSketch.customers.filter { sketch.result($0.id).isAdmittedByWhere }
        return VStack(spacing: 6) {
            HStack(spacing: 6) {
                ForEach(AbsenceSketch.customers, id: \.id) { person in
                    let passes = sketch.result(person.id).isAdmittedByWhere
                    RowChip(text: "\(person.id) \(person.name)", tint: done ? (passes ? RowInk.kept : RowInk.dropped) : RowInk.left,
                            look: done ? (passes ? .lit : .gone) : person.id == id ? .lit : .idle)
                }
            }
            FigureNote(done ? lang.t("rows returned: **\(passed.count) of 5**", "linhas devolvidas: **\(passed.count) de 5**") : lang.t("the rows of `customers`, tested one by one", "as linhas de `customers`, testadas uma a uma"))
        }
        .accessibilityElement(children: .combine)
    }

    private func note(_ sketch: AbsenceSketch, _ step: Int) -> String {
        let tests = sketch.tests(id), result = sketch.result(id), nulls = tests.count { $0 == .unknown }
        let known = lang.many(nulls, "NULL", "NULLs", "NULL", "NULL")
        switch (step, way) {
        case (0, .notIn): return lang.t("The subquery becomes a list of \(lang.many(sketch.list.count, "value", "values", "valor", "valores")).", "A subconsulta vira uma lista de \(lang.many(sketch.list.count, "value", "values", "valor", "valores")).")
        case (0, .notExists): return lang.t("The subquery has \(lang.many(sketch.list.count, "row", "rows", "linha", "linhas")) to try.", "A subconsulta tem \(lang.many(sketch.list.count, "row", "rows", "linha", "linhas")) para tentar.")
        case (1, .notIn): return lang.t("`\(id) NOT IN (…)` is one `<>` per value of the list.", "`\(id) NOT IN (…)` é um `<>` para cada valor da lista.")
        case (1, .notExists): return lang.t("`EXISTS` looks for a row whose `referred_by` is \(id).", "O `EXISTS` procura uma linha com `referred_by` igual a \(id).")
        case (2, .notIn): return nulls == 0 ? lang.t("With no NULL in the list, each test gives TRUE or FALSE.", "Sem NULL na lista, cada teste dá TRUE ou FALSE.")
            : lang.t("Comparing with NULL gives NULL: is \(id) different from something nobody knows?", "Comparar com NULL dá NULL: o \(id) é diferente de algo que ninguém sabe?")
        case (2, .notExists): return tests.contains(.yes) ? lang.t("It stops at the first TRUE and doesn't read the rest.", "Ele para no primeiro TRUE e não lê o resto.")
            : lang.t("No row gave TRUE. A NULL doesn't count as a match.", "Nenhuma linha deu TRUE. Um NULL não conta como par.")
        case (_, .notIn):
            return switch result {
            case .no: lang.t("One FALSE settles the `AND`: \(id) is in the list. The row is dropped, and rightly so.", "Um FALSE decide o `AND`: o \(id) está na lista. A linha cai, e é o certo.")
            case .unknown: lang.t("No FALSE, but \(known): the `AND` can't reach TRUE. The row is dropped **even though \(id) isn't in the list**.",
                                  "Nenhum FALSE, mas \(known): o `AND` não chega a TRUE. A linha cai **mesmo sem o \(id) estar na lista**.")
            case .yes: lang.t("Every test gave TRUE, and the row passes.", "Todos os testes deram TRUE, e a linha passa.")
            }
        case (_, .notExists):
            return result == .yes
                ? lang.t("`EXISTS` is FALSE, `NOT EXISTS` is TRUE, and the row passes. There is no third value here.", "`EXISTS` é FALSE, `NOT EXISTS` é TRUE, e a linha passa. Aqui não há terceiro valor.")
                : lang.t("`EXISTS` is TRUE, so `NOT EXISTS` is FALSE: \(id) referred someone.", "`EXISTS` é TRUE, então `NOT EXISTS` é FALSE: o \(id) indicou alguém.")
        }
    }
}

// MARK: Division

/// Customers as rows, books as columns. The reader picks the required books and the row to walk through.
private struct DivisionFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var required: Set<Int> = [27, 28, 29]
    @State private var buyer = 1

    private struct Choice: Hashable { let required: Set<Int>, buyer: Int }

    var body: some View {
        let sketch = DivisionSketch(required: required.sorted())
        let person = DivisionSketch.buyers.first { $0.id == buyer }!
        let walk = sketch.walk(person.bought)
        VStack(spacing: 12) {
            FigureNote(lang.t("Check the required books. Click a customer to go through that row.", "Marque os livros exigidos. Clique num cliente para percorrer a linha dele."), lines: .center)
            FigureSteps(notes: (0...walk.count).map { note(sketch, person, walk, $0) }, start: walk.count, pace: .milliseconds(1700)) { step in
                grid(sketch, walk, step)
            }
            .id(Choice(required: required, buyer: buyer))
            HStack(spacing: 12) {
                ScoreTile("\(DivisionSketch.buyers.count { sketch.lacksNone($0.bought) })", lang.t("by double `NOT EXISTS`", "pelo `NOT EXISTS` duplo"), tint: RowInk.left)
                ScoreTile("\(DivisionSketch.buyers.count { sketch.countMatches($0.bought) })", lang.t("by counting", "pela contagem"), tint: RowInk.right)
            }
        }
    }

    private func grid(_ sketch: DivisionSketch, _ walk: [Int], _ step: Int) -> some View {
        Grid(horizontalSpacing: 5, verticalSpacing: 5) {
            GridRow(alignment: .bottom) {
                FigureNote(lang.t("customer", "cliente")).fixedSize().gridColumnAlignment(.leading)
                ForEach(DivisionSketch.books, id: \.id) { book in
                    VStack(spacing: 3) {
                        FigureNote(book.name, color: required.contains(book.id) ? RowInk.key : Theme.secondary).fixedSize()
                        Toggle(lang.t("require \(book.name)", "exigir \(book.name)"), isOn: Binding { required.contains(book.id) } set: { on in
                            withAnimation(.smooth) { if on { required.insert(book.id) } else { required.remove(book.id) } }
                        })
                        .labelsHidden()
                        .toggleStyle(.checkbox)
                        .figureControls()
                    }
                }
                FigureNote("NOT\nEXISTS", color: RowInk.left, lines: .center).fixedSize()
                FigureNote("count", color: RowInk.right, lines: .center).fixedSize()
            }
            ForEach(DivisionSketch.buyers, id: \.id) { person in
                let selected = person.id == buyer
                GridRow {
                    Button { withAnimation(.smooth) { buyer = person.id } } label: {
                        RowChip(text: person.name, tint: RowInk.left, look: selected ? .lit : .idle).contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    ForEach(DivisionSketch.books, id: \.id) { cell(person.bought, $0.id, asked: selected && walk.prefix(step).contains($0.id), waiting: selected && !walk.prefix(step).contains($0.id)) }
                    verdict(sketch.lacksNone(person.bought), hidden: selected && step < walk.count)
                    verdict(sketch.countMatches(person.bought), hidden: false)
                }
            }
        }
    }

    private func cell(_ bought: Set<Int>, _ book: Int, asked: Bool, waiting: Bool) -> some View {
        let has = bought.contains(book), needed = required.contains(book)
        let s = scale.figureScale
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        let tint = has ? RowInk.kept : needed ? RowInk.dropped : Theme.tertiary
        return Group {
            if has { Image(systemName: "checkmark").accessibilityRemoveTraits(.isSelected).fontWeight(.bold) } else { Text(needed ? lang.t("missing", "falta") : "") }
        }
        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold))
        .foregroundStyle(needed ? tint : Theme.secondary)
        .frame(width: 52 * s, height: 25 * s)
        .background(tint.opacity(needed ? (asked ? 0.3 : 0.14) : 0.03), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(asked ? 1 : 0.35), lineWidth: asked ? 2 : 1))
        .opacity(needed ? (waiting ? 0.45 : 1) : 0.45)
        .accessibilityLabel(has ? lang.t("bought", "comprou") : needed ? lang.t("missing", "falta") : lang.t("didn't buy, not required", "não comprou, não exigido"))
    }

    private func verdict(_ yes: Bool, hidden: Bool) -> some View {
        Image(systemName: hidden ? "ellipsis" : yes ? "checkmark.circle.fill" : "xmark.circle").accessibilityRemoveTraits(.isSelected)
            .font(Theme.scaled(15, scale: scale, maxFactor: 1.4, weight: .medium))
            .foregroundStyle(hidden ? Theme.secondary : yes ? RowInk.kept : RowInk.dropped)
            .frame(height: 25 * scale.figureScale)
            .accessibilityLabel(hidden ? "…" : yes ? lang.t("accepted", "aceito") : lang.t("rejected", "recusado"))
    }

    private func note(_ sketch: DivisionSketch, _ person: (id: Int, name: String, bought: Set<Int>), _ walk: [Int], _ step: Int) -> String {
        if required.isEmpty {
            return lang.t("Nothing is required, so nothing is missing, and the double negation accepts **everyone**. The count has no row to group and returns **no one**.",
                          "Nada é exigido, então nada falta, e a dupla negação aceita **todos**. A contagem não tem linha para agrupar e não devolve **ninguém**.")
        }
        guard step > 0 else {
            return lang.t("Is there a required book that \(person.name) didn't buy? The inner query looks for one.", "Existe um livro exigido que \(person.name) não comprou? A consulta de dentro procura um.")
        }
        let name = DivisionSketch.books.first { $0.id == walk[step - 1] }!.name
        if !person.bought.contains(walk[step - 1]) {
            return lang.t("\(name) is missing. One is enough: the search stops, and \(person.name) is **out**.", "Falta \(name). Um basta: a busca para, e \(person.name) fica **fora**.")
        }
        return step == walk.count
            ? lang.t("\(name): bought. None is missing, and \(person.name) is **in the answer**.", "\(name): comprou. Não falta nenhum, e \(person.name) entra **na resposta**.")
            : lang.t("\(name): bought. Next.", "\(name): comprou. Próximo.")
    }
}

// MARK: Anatomy of a relation

/// A relation the reader changes: rows come in and go out, a column appears, and shuffling changes nothing.
private struct RelationAnatomyFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var columns = [0, 1, 2, 3]
    @State private var rows = [1, 2, 21]
    @State private var said = Change.none

    private enum Change { case none, insert, delete, addColumn, dropColumn, shuffle }

    private static let attributes: [(name: String, domain: String, width: CGFloat)] = [
        ("id", "int", 34), ("name", "text", 92), ("state", "char(2)", 50), ("created_at", "date", 80), ("city", "text", 72),
    ]
    private static let tuples: [Int: [String]] = [
        1: ["1", "Ana Souza", "SP", "2024-01-15", "São Paulo"], 2: ["2", "Bruno Lima", "RJ", "2024-02-03", "Rio"],
        21: ["21", "Úrsula Pinto", "NULL", "2025-01-10", "NULL"], 30: ["30", "Davi Moura", "SP", "2025-09-14", "São Paulo"],
    ]

    var body: some View {
        VStack(spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { buttons }
                VStack(spacing: 8) { buttons }
            }
            .figureControls()
            table
            HStack(spacing: 12) {
                ScoreTile("\(columns.count)", lang.t("degree (attributes)", "grau (atributos)"), tint: RowInk.left, lit: said == .addColumn || said == .dropColumn || said == .none)
                ScoreTile("\(rows.count)", lang.t("cardinality (tuples)", "cardinalidade (tuplas)"), tint: RowInk.right, lit: said == .insert || said == .delete || said == .none)
            }
            FigureNote(note, color: Theme.text, reserving: [lang.t("The **body** changed: a different relation value, same header. `INSERT` and `DELETE` change the cardinality.", "O **corpo** mudou: outro valor de relação, mesmo cabeçalho. `INSERT` e `DELETE` mudam a cardinalidade.")], lines: .center)
                .frame(maxWidth: 480 * scale.figureScale)
        }
    }

    @ViewBuilder private var buttons: some View {
        HStack(spacing: 8) {
            Button("INSERT") { change(.insert) { rows.append(30) } }.disabled(rows.contains(30))
            Button("DELETE") { change(.delete) { rows.removeAll { $0 == (rows.contains(30) ? 30 : rows.last) } } }.disabled(rows.count == 1)
            if columns.contains(4) {
                Button("DROP COLUMN city") { change(.dropColumn) { columns.removeAll { $0 == 4 } } }
            } else {
                Button("ADD COLUMN city") { change(.addColumn) { columns.append(4) } }
            }
        }
        Button(lang.t("Shuffle", "Embaralhar"), systemImage: "shuffle") { change(.shuffle) { columns = moved(columns); rows = moved(rows) } }
    }

    private func change(_ what: Change, _ action: () -> Void) {
        withAnimation(.spring(duration: 0.5)) { said = what; action() }
    }

    /// Another order, always different from the current one.
    private func moved(_ items: [Int]) -> [Int] {
        guard items.count > 1 else { return items }
        var next = items.shuffled()
        while next == items { next.shuffle() }
        return next
    }

    private var note: String {
        switch said {
        case .none: lang.t("The **header** is the set of attributes, each with a domain. The **body** is the set of tuples.", "O **cabeçalho** é o conjunto de atributos, cada um com um domínio. O **corpo** é o conjunto de tuplas.")
        case .insert, .delete: lang.t("The **body** changed: a different relation value, same header. `INSERT` and `DELETE` change the cardinality.", "O **corpo** mudou: outro valor de relação, mesmo cabeçalho. `INSERT` e `DELETE` mudam a cardinalidade.")
        case .addColumn, .dropColumn: lang.t("The **header** changed, and that takes DDL. The degree is part of the schema.", "O **cabeçalho** mudou, e isso exige DDL. O grau faz parte do esquema.")
        case .shuffle: lang.t("**It is the same relation.** Attributes and tuples are sets: the position in the drawing says nothing.", "**É a mesma relação.** Atributos e tuplas são conjuntos: a posição no desenho não diz nada.")
        }
    }

    // MARK: The table, with each cell in its place

    private var table: some View {
        let s = scale.figureScale, height = 30 * s, head = 42 * s, gap = 4 * s
        var x: CGFloat = 0, lefts: [Int: CGFloat] = [:]
        for column in columns {
            lefts[column] = x
            x += Self.attributes[column].width * s + gap
        }
        let width = x - gap, tall = head + CGFloat(rows.count) * (height + gap)
        return ScrollView(.horizontal) {
            ZStack(alignment: .topLeading) {
                ForEach(columns, id: \.self) { column in
                    let wide = Self.attributes[column].width * s
                    header(column, width: wide, height: head).position(x: lefts[column]! + wide / 2, y: head / 2).transition(.opacity)
                    ForEach(rows, id: \.self) { row in
                        let place = CGFloat(rows.firstIndex(of: row) ?? 0)
                        ValueBox(text: Self.tuples[row]![column], tint: Self.tuples[row]![column] == "NULL" ? RowInk.null : RowInk.right, width: Self.attributes[column].width, height: 30, size: 11.5)
                            .position(x: lefts[column]! + wide / 2, y: head + gap + place * (height + gap) + height / 2)
                            .transition(.opacity)
                    }
                }
            }
            .frame(width: width, height: tall)
        }
        .scrollIndicators(.never)
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .frame(maxWidth: width)
        // Four rows have room reserved: the INSERT doesn't push the text.
        .frame(height: head + 4 * (height + gap), alignment: .top)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(rows.map { row in columns.map { "\(Self.attributes[$0].name) \(Self.tuples[row]![$0])" }.joined(separator: ", ") }.joined(separator: "; "))
    }

    private func header(_ column: Int, width: CGFloat, height: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        return VStack(spacing: 1) {
            Text(Self.attributes[column].name).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced)).foregroundStyle(RowInk.left)
            Text(Self.attributes[column].domain).font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, design: .monospaced)).foregroundStyle(Theme.secondary)
        }
        .fixedSize()
        .frame(width: width, height: height)
        .background(RowInk.left.opacity(0.14), in: shape)
        .overlay(shape.strokeBorder(RowInk.left.opacity(0.5)))
    }
}

// MARK: The first plan

/// The anti-join's plan, highlighted in the order it works: from the inside out.
private struct FirstPlanFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        FigureSteps(notes: notes, pace: .milliseconds(3000)) { step in
            OutlineTree([
                OutlineNode(0, depth: 0, "Hash Anti Join", note: lang.t("3 rows out", "saem 3 linhas"), tint: RowInk.work),
                OutlineNode(1, depth: 1, "Seq Scan on customers", note: lang.t("30 rows", "30 linhas"), tint: RowInk.left),
                OutlineNode(2, depth: 1, "Hash", note: lang.t("a hash table in memory", "uma tabela hash na memória"), tint: RowInk.right),
                OutlineNode(3, depth: 2, "Seq Scan on orders", note: lang.t("240 rows", "240 linhas"), tint: RowInk.right),
            ], selected: [[0, 1, 2, 3], [3], [2, 3], [1], [0]][step])
        }
    }

    private var notes: [String] {
        [lang.t("Each box is a step of the plan. It takes rows from the boxes indented below it and hands rows to the one above.",
                "Cada caixa é uma etapa do plano. Ela recebe linhas das caixas recuadas embaixo dela e entrega linhas à de cima."),
         lang.t("Start at the most indented one. `Seq Scan` reads the whole table, page by page.", "Comece pela mais recuada. `Seq Scan` lê a tabela inteira, página por página."),
         lang.t("`Hash` stores the 240 orders by `customer_id`, so that a lookup by customer is direct.", "`Hash` guarda os 240 pedidos pelo `customer_id`, para que a procura por cliente seja direta."),
         lang.t("With the hash table ready, the 30 customers go past it, one by one.", "Com a tabela hash pronta, os 30 clientes passam por ela, um a um."),
         lang.t("Each customer is looked up in the hash table. Being an `Anti Join`, it lets through those **without** a match: 3.", "Cada cliente é procurado na tabela hash. Por ser `Anti Join`, passam os que **não** têm par: 3.")]
    }
}
