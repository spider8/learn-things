import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Chapter 14: the B-tree search, from the root to the row.
enum C14TreeFigures: String, FigureGroup {
    case bTreeSearch = "btree-search"

    var body: some View {
        switch self {
        case .bTreeSearch: BTreeSearchFigure()
        }
    }
}

private struct BTreeSearchFigure: View {
    private enum Choice: Hashable { case one, range, list, typed }

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var choice = Choice.one
    @State private var typed = 150_000

    private var query: BTreeWalk.Query {
        switch choice {
        case .one: .one(5)
        case .range: .range(1000, 1100)
        case .list: .list([5, 6, 900, 70000])
        case .typed: .one(typed)
        }
    }

    var body: some View {
        let walk = BTreeWalk(query)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Condition", "Condição"), selection: $choice, options: [
                (.one, "id = 5"), (.range, "BETWEEN 1000 AND 1100"), (.list, "IN (5, 6, 900, 70000)"), (.typed, lang.t("another id", "outro id")),
            ])
            // The command and the field take the same place: switching between them doesn't push the drawing.
            ZStack {
                LiveSQL("SELECT * FROM events WHERE \(query.condition)", reserving: ["SELECT * FROM events WHERE id IN (5, 6, 900, 70000)"])
                    .opacity(choice == .typed ? 0 : 1)
                    .accessibilityHidden(choice == .typed)
                if choice == .typed {
                    HStack(spacing: 6) {
                        LiveSQL("SELECT * FROM events WHERE id =")
                        TextField("id", value: $typed, format: TypedIntegerFormat(lang))
                            .accessibilityLabel("id")
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 12.5 * min(scale, 1.4), design: .monospaced))
                            .frame(width: 78 * scale.figureScale)
                            .help(lang.t("The table has ids 1 to 200,000", "A tabela tem os ids de 1 a 200.000"))
                    }
                }
            }
            FigureSteps(notes: walk.steps.map { note($0, walk) }) { BTreeSearchStage(walk: walk, step: walk.steps[$0]) }
                .id(query)
        }
    }

    private func note(_ step: BTreeWalk.Step, _ walk: BTreeWalk) -> String {
        let key = lang.number(step.key), keys = BTreeWalk.keys(step.leaf), block = lang.number(BTreeWalk.block(step.leaf))
        switch step.level {
        case nil:
            return lang.t("200,000 rows in 1,525 pages. The index over `id` has 547 leaves, two inner pages and a root, and the search starts at the **root**.",
                          "200 mil linhas em 1.525 páginas. O índice sobre o `id` tem 547 folhas, duas páginas internas e uma raiz, e a busca começa pela **raiz**.")
        case .root:
            let again = step.descents > 1 ? lang.t("Descent \(step.descents), for \(key). ", "Descida \(step.descents), pelo \(key). ") : ""
            return again + (step.inner == 0
                ? lang.t("\(key) is less than 103,945, so the way is the first pointer: page 3.", "\(key) é menor que 103.945, então o caminho é o primeiro ponteiro: a página 3.")
                : lang.t("\(key) is not less than 103,945, so the way is the second pointer: page 289.", "\(key) não é menor que 103.945, então o caminho é o segundo ponteiro: a página 289."))
        case .inner:
            return lang.t("The right pointer is the one with the largest key that does not exceed \(key). It leads to leaf \(block), which keeps ids \(lang.number(keys.lowerBound)) to \(lang.number(keys.upperBound)).",
                          "O ponteiro certo é o da maior chave que não passa de \(key). Ele leva à folha \(block), que guarda os ids de \(lang.number(keys.lowerBound)) a \(lang.number(keys.upperBound)).")
        case .leaf:
            guard let matches = step.matches else {
                return lang.t("This is where \(key) would be, and it isn't: the leaf goes from \(lang.number(keys.lowerBound)) to \(lang.number(keys.upperBound)). The search ends here, with **3 pages, no row**, and no page of the table is read.",
                              "É aqui que o \(key) estaria, e ele não está: a folha vai de \(lang.number(keys.lowerBound)) a \(lang.number(keys.upperBound)). A busca acaba aqui, com **3 páginas e nenhuma linha**, e nenhuma página da tabela é lida.")
            }
            if step.followed {
                return lang.t("No new descent: the leaf points to its neighbour, page \(block). It hands over \(lang.number(matches.lowerBound)) to \(lang.number(matches.upperBound)) and, at \(lang.number(matches.upperBound + 1)), the scan stops.",
                              "Nenhuma descida nova: a folha aponta para a vizinha, a página \(block). Ela entrega de \(lang.number(matches.lowerBound)) a \(lang.number(matches.upperBound)) e, no \(lang.number(matches.upperBound + 1)), a leitura para.")
            }
            if case .list = walk.query, matches.count > 1 {
                return lang.t("5 and 6 live on the same leaf, so one descent serves both. Each entry holds the key and the `ctid`: the page and the position of the row.",
                              "O 5 e o 6 moram na mesma folha, e uma descida serve aos dois. Cada entrada guarda a chave e o `ctid`: a página e a posição da linha.")
            }
            if matches.count > 1 {
                return lang.t("The entry 1,000 was found. From here on the keys are in order: the scan just walks to the end of the leaf.",
                              "A entrada 1.000 foi achada. Daqui em diante as chaves estão em ordem: a leitura só anda até o fim da folha.")
            }
            let table = EventsTable.shared
            return lang.t("The leaf has the key and, next to it, the `ctid` `(\(table.page(step.key)),\(table.position(step.key)))`: where the row lives in the table.",
                          "A folha tem a chave e, ao lado, o `ctid` `(\(table.page(step.key)),\(table.position(step.key)))`: onde a linha mora na tabela.")
        case .table:
            let done = step.pages == walk.steps.last!.pages && (step.leaf == walk.steps.last!.leaf)
            if step.followed {
                return lang.t("Both rows are on page 8, already read. **101 rows, 6 pages**: the range cost one descent and one neighbour.",
                              "As duas linhas estão na página 8, que já foi lida. **101 linhas, 6 páginas**: a faixa custou uma descida e uma vizinha.")
            }
            if case .range = walk.query {
                return lang.t("The 99 rows of this leaf sit on two pages of the table, because the table was written in `id` order.",
                              "As 99 linhas desta folha estão em duas páginas da tabela, porque a tabela foi gravada em ordem de `id`.")
            }
            if case .list = walk.query {
                return done
                    ? lang.t("Three descents and three pages of the table: **12 pages** for four rows.", "Três descidas e três páginas da tabela: **12 páginas** para quatro linhas.")
                    : lang.t("The index is done with this key; the row is on page \(step.heap.last!) of the table.", "O índice terminou com esta chave; a linha está na página \(step.heap.last!) da tabela.")
            }
            return lang.t("The last hop is to the table, for the other columns. **4 pages** among the 2,076 of the index and the table.",
                          "O último salto é à tabela, atrás das outras colunas. **4 páginas** entre as 2.076 do índice e da tabela.")
        }
    }
}

/// The four levels, from top to bottom: the root, the internal page, the leaf and the table.
private struct BTreeSearchStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Namespace private var key
    let walk: BTreeWalk
    let step: BTreeWalk.Step

    private func reached(_ level: BTreeWalk.Level) -> Bool { level.rawValue <= step.level?.rawValue ?? -1 }

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 18) {
                level(.root, lang.t("root · page 290", "raiz · página 290")) { root }
                level(.inner, reached(.root) ? lang.t("inner · page \(BTreeWalk.inners[step.inner])", "interna · página \(BTreeWalk.inners[step.inner])") : lang.t("inner · 2 pages", "internas · 2 páginas")) { inner }
                level(.leaf, reached(.inner) ? lang.t("leaf · page \(BTreeWalk.block(step.leaf))", "folha · página \(BTreeWalk.block(step.leaf))") : lang.t("leaves · 547 pages", "folhas · 547 páginas")) { leaf }
                level(.table, lang.t("table · 1,525 pages", "tabela · 1.525 páginas")) { table }
            }
            .wires(wires)
            ScoreRow {
                ScoreTile("\(step.descents)", lang.t("descents", "descidas"), tint: AccessInk.index)
                ScoreTile("\(step.indexPages)", lang.t("index pages", "páginas do índice"), tint: AccessInk.index)
                ScoreTile("\(step.heap.count)", lang.t("table pages", "páginas da tabela"), tint: AccessInk.table)
            }
        }
        .frame(maxWidth: 620 * scale.figureScale)
    }

    /// The leaf the descent arrived at.
    private var descended: Int { BTreeWalk.leaf(of: step.key) }

    private var wires: [Wire] {
        var wires: [Wire] = []
        if reached(.root) { wires.append(Wire(from: "root", to: "inner")) }
        if reached(.inner), !step.followed { wires.append(Wire(from: "pointer", to: "leaf")) }
        if reached(.table) {
            // From each page, the first matching row among those the leaf shows.
            let shown = cells(BTreeWalk.keys(step.leaf)).compactMap(\.id).filter(matches)
            for page in shownPages {
                if let id = shown.first(where: { EventsTable.shared.page($0) == page }) { wires.append(Wire(from: "entry\(id)", to: "page\(page)", tint: AccessInk.table)) }
            }
        }
        return wires
    }

    private func level(_ level: BTreeWalk.Level, _ title: String, @ViewBuilder _ content: () -> some View) -> some View {
        let active = step.level == level
        return VStack(spacing: 5) {
            // On the left, so the wire coming from above doesn't cross the name.
            HStack(spacing: 7) {
                Text(title)
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit())
                    .foregroundStyle(active ? AccessInk.now : Theme.secondary)
                    .contentTransition(.numericText())
                if active, level != .table {
                    KeyChip(lang.number(step.key), tint: AccessInk.now, look: .lit, size: 11).matchedGeometryEffect(id: "key", in: key)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 22 * scale.figureScale, alignment: .leading)
            content().opacity(reached(level) || step.level == nil ? 1 : 0.55)
        }
    }

    private func box(_ tint: Color, active: Bool, @ViewBuilder _ content: () -> some View) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return HStack(spacing: 5) { content() }
            .padding(6)
            .background(tint.opacity(0.07), in: shape)
            .background(Theme.panel, in: shape)
            .overlay(shape.strokeBorder(active ? AccessInk.now : tint.opacity(0.5), lineWidth: active ? 1.75 : 1))
    }

    private var root: some View {
        box(AccessInk.index, active: step.level == .root) {
            ForEach(0..<2, id: \.self) { i in
                pointer(i == 0 ? "−∞" : lang.number(BTreeWalk.firstKey(BTreeWalk.firstInnerLeaves)), page: BTreeWalk.inners[i], lit: reached(.root) && step.inner == i)
                    .wireEnd(step.inner == i ? "root" : "root-other")
            }
        }
    }

    private var inner: some View {
        // Whoever came through the sibling didn't pass here: the highlighted pointer is still the descent's.
        let first = step.inner == 0 ? 0 : BTreeWalk.firstInnerLeaves, last = step.inner == 0 ? BTreeWalk.firstInnerLeaves - 1 : BTreeWalk.leaves - 1
        // The window around the chosen pointer; the rest of the page goes into the ellipsis.
        let start = min(max(descended - 1, first), last - 3)
        return ViewThatFits(in: .horizontal) {
            innerBox(first: first, last: last, window: start...(start + 3))
            innerBox(first: first, last: last, window: start...(start + 2))
        }
        .wireEnd("inner")
    }

    private func innerBox(first: Int, last: Int, window: ClosedRange<Int>) -> some View {
        box(AccessInk.index, active: step.level == .inner) {
            if window.lowerBound > first { more(window.lowerBound - first) }
            ForEach(Array(window), id: \.self) { leaf in
                pointer(leaf == first ? "−∞" : lang.number(BTreeWalk.firstKey(leaf)), page: BTreeWalk.block(leaf), lit: reached(.inner) && descended == leaf)
                    .wireEnd(descended == leaf ? "pointer" : "pointer\(leaf)")
            }
            if window.upperBound < last { more(last - window.upperBound) }
        }
    }

    private func more(_ count: Int) -> some View {
        Text("+\(count)")
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.4).monospacedDigit())
            .foregroundStyle(Theme.tertiary)
            .fixedSize()
            .accessibilityLabel(lang.t("\(count) more", "mais \(count)"))
    }

    /// A separator and the page it leads to.
    private func pointer(_ key: String, page: Int, lit: Bool) -> some View {
        VStack(spacing: 2) {
            KeyChip(key, look: lit ? .lit : .plain)
            Text(lang.t("page \(page)", "pág. \(page)"))
                .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, weight: lit ? .semibold : .regular).monospacedDigit())
                .foregroundStyle(lit ? AccessInk.now : Theme.secondary)
                .fixedSize()
        }
    }

    private var leaf: some View {
        let keys = BTreeWalk.keys(step.leaf), reached = reached(.leaf), table = EventsTable.shared
        return VStack(spacing: 6) {
            Ribbon(count: BTreeWalk.leaves, tint: AccessInk.index, marks: self.reached(.inner) ? [.init(range: step.leaf..<(step.leaf + 1), tint: AccessInk.now)] : [])
                .accessibilityHidden(true)
            box(AccessInk.index, active: step.level == .leaf) {
                ForEach(cells(keys), id: \.self) { cell in
                    if let id = cell.id {
                        let on = reached && matches(id)
                        VStack(spacing: 2) {
                            KeyChip(lang.number(id), tint: on ? AccessInk.kept : AccessInk.index, look: on ? .lit : .plain, size: 11.5)
                            Text(verbatim: on ? "(\(table.page(id)),\(table.position(id)))" : " ")
                                .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                                .foregroundStyle(AccessInk.table)
                                .fixedSize()
                        }
                        .wireEnd("entry\(id)")
                    } else {
                        VStack(spacing: 2) {
                            Text("…").foregroundStyle(Theme.tertiary).padding(.vertical, 3)
                            Text(" ").font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                        }
                    }
                }
                Image(systemName: "arrow.right")
                    .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4, weight: .semibold))
                    .foregroundStyle(step.followed ? AccessInk.now : Theme.tertiary)
                    .accessibilityLabel(lang.t("points to the next leaf", "aponta para a folha seguinte"))
            }
            .wireEnd("leaf")
        }
    }

    private struct Cell: Hashable { let id: Int?, gap: Int }

    private func matches(_ id: Int) -> Bool {
        if case .list(let ids) = walk.query { return ids.contains(id) }
        return step.matches?.contains(id) ?? false
    }

    /// The keys the leaf shows: both ends of what matches and one neighbor on each side.
    private func cells(_ keys: ClosedRange<Int>) -> [Cell] {
        // Without the key, those at the end where it would be.
        let near = min(max(step.key, keys.lowerBound), keys.upperBound)
        let from = step.matches?.lowerBound ?? near, to = step.matches?.upperBound ?? near
        var shown = Set([keys.lowerBound, from - 1, from, to, to + 1, keys.upperBound].filter(keys.contains))
        if shown.count < 6 { shown.formUnion([from + 1, from + 2, from - 2].filter(keys.contains).prefix(6 - shown.count)) }
        var cells: [Cell] = [], last: Int?
        for id in shown.sorted() {
            if let last, id > last + 1 { cells.append(Cell(id: nil, gap: id)) }
            cells.append(Cell(id: id, gap: 0))
            last = id
        }
        return cells
    }

    /// The table pages in view: those of the current leaf last.
    private var shownPages: [Int] {
        guard let matches = step.matches, reached(.table) else { return [] }
        let ids = Array(matches).filter(self.matches)
        return Array(Set(ids.map(EventsTable.shared.page))).sorted()
    }

    private var table: some View {
        let shared = EventsTable.shared, now = shownPages
        // A page not yet read holds its place, so the drawing doesn't change height.
        let pages = step.heap.isEmpty ? [shared.page(min(max(step.key, 1), EventsTable.rows))] : step.heap
        return VStack(spacing: 6) {
            Ribbon(count: shared.pageCount, tint: AccessInk.table, marks: step.heap.map { .init(range: $0..<($0 + 1), tint: now.contains($0) ? AccessInk.now : AccessInk.kept) })
                .accessibilityHidden(true)
            HStack(spacing: 14) {
                ForEach(pages, id: \.self) { page in
                    let rows = shared.rows(in: page), read = step.heap.contains(page)
                    RowSheet(title: lang.t("page \(page)", "página \(page)"), rows: rows.count, lit: nil, others: read ? lit(rows) : [], active: step.level == .table && now.contains(page))
                        .wireEnd("page\(page)")
                        .opacity(read ? 1 : 0)
                }
            }
        }
    }

    /// The rows used from a page, up to this step.
    private func lit(_ rows: ClosedRange<Int>) -> Set<Int> {
        let upTo = step.matches?.upperBound ?? step.key - 1
        let ids = switch walk.query {
        case .one(let id): [id]
        case .range(let a, let b): Array(a...b)
        case .list(let list): list
        }
        return Set(ids.filter { rows.contains($0) && $0 <= upTo }.map { $0 - rows.lowerBound + 1 })
    }
}
