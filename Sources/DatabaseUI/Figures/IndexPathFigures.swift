import LearnCore
import LearnUI
import PieceUI
import SwiftUI

/// Where a query goes through when there is an index, and when the index helps.
enum IndexPathFigures: String, FigureGroup {
    case descents = "index-descents"
    case composite = "composite-order"

    var body: some View {
        switch self {
        case .descents: IndexDescentsFigure()
        case .composite: CompositeOrderFigure()
        }
    }
}

/// Six customers, in an index by name and in the table, and each query's path through them.
nonisolated enum IndexRoute: CaseIterable, Sendable {
    case both, covering, scan

    struct Row: Hashable, Sendable {
        let id: Int
        let name: String
    }

    struct Page: Sendable {
        let number: Int
        var rows: [Row] = []
        /// The keys of a table interior page.
        var keys: [Int] = []
    }

    static let indexRoot = Page(number: 3, rows: [.init(id: 18, name: "caio")])
    static let indexLeaves = [
        Page(number: 5, rows: [.init(id: 7, name: "ana"), .init(id: 31, name: "ana"), .init(id: 2, name: "bia")]),
        Page(number: 6, rows: [.init(id: 5, name: "dora"), .init(id: 11, name: "eva")]),
    ]
    static let tableRoot = Page(number: 2, keys: [5, 11])
    static let tableLeaves = [
        Page(number: 7, rows: [.init(id: 2, name: "bia"), .init(id: 5, name: "dora")]),
        Page(number: 8, rows: [.init(id: 7, name: "ana"), .init(id: 11, name: "eva")]),
        Page(number: 9, rows: [.init(id: 18, name: "caio"), .init(id: 31, name: "ana")]),
    ]

    enum Step: Equatable, Sendable {
        /// The index, from root to leaf, down to the first `'ana'`.
        case indexRoot, indexLeaf
        case entry(Int)
        case tableRoot(Int)
        case row(Int, page: Int)
        case past
        case scanRoot
        case scanLeaf(Int, finds: Int?)
        case end

        /// The page the step reads; the other steps use one already in hand.
        var visit: Int? {
            switch self {
            case .indexRoot: 3
            case .indexLeaf: 5
            case .tableRoot, .scanRoot: 2
            case .row(_, let page): page
            case .scanLeaf(let page, _): page
            case .entry, .past, .end: nil
            }
        }
    }

    var steps: [Step] {
        switch self {
        case .both: [.indexRoot, .indexLeaf, .tableRoot(7), .row(7, page: 8), .entry(31), .tableRoot(31), .row(31, page: 9), .past, .end]
        case .covering: [.indexRoot, .indexLeaf, .entry(31), .past, .end]
        case .scan: [.scanRoot, .scanLeaf(7, finds: nil), .scanLeaf(8, finds: 7), .scanLeaf(9, finds: 31), .end]
        }
    }

    var sql: String { self == .covering ? "SELECT id FROM customer WHERE name = 'ana'" : "SELECT * FROM customer WHERE name = 'ana'" }
    var visits: [Int] { steps.compactMap(\.visit) }
}

private struct IndexDescentsFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var route = IndexRoute.both

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Query", "Consulta"), selection: $route, options: [
                (.both, "SELECT *"),
                (.covering, "SELECT id"),
                (.scan, lang.t("SELECT *, no index", "SELECT *, sem índice")),
            ])
            LiveCode([route.sql])
            FigureSteps(notes: route.steps.map(note), pace: .milliseconds(1900)) { step in
                VStack(spacing: 12) {
                    ViewThatFits(in: .horizontal) {
                        // The ideal width is fixed: the scene's would grow with the height, and it
                        // would seem not to fit.
                        stage(step, wide: true).frame(minWidth: 600, idealWidth: 600)
                        stage(step, wide: false)
                    }
                    tally(step)
                }
            }
            .id(route)
        }
    }

    private func stage(_ step: Int, wide: Bool) -> some View {
        let staging = RouteStaging(route: route, step: step, wide: wide, lang: lang)
        return StageView(scene: staging.scene, size: RouteStaging.size(wide: wide), growth: wide ? 1.1 : 1.25, spoken: staging.spoken)
    }

    private func tally(_ step: Int) -> some View {
        let seen = route.steps.prefix(step + 1).compactMap(\.visit), index = seen.filter { [3, 5, 6].contains($0) }.count
        return FlowLayout(spacing: 8) {
            ValueChip(name: lang.t("index pages read", "páginas lidas do índice"), value: "\(index)", tint: PagePalette.color(.indexLeaf))
            ValueChip(name: lang.t("of the table", "da tabela"), value: "\(seen.count - index)", tint: PagePalette.color(.tableLeaf))
        }
        .monospacedDigit()
    }

    private func note(_ step: IndexRoute.Step) -> String {
        switch step {
        case .indexRoot: lang.t("The search begins at the index's root. `'ana'` comes before `'caio'`, so it goes to the child on the left.", "A busca começa na raiz do índice. `'ana'` vem antes de `'caio'`, então ela segue para o filho da esquerda.")
        case .indexLeaf where route == .covering: lang.t("The first entry with `'ana'` is here, and it already holds the rowid, **7**. The query asks only for `id`, which is the rowid.", "A primeira entrada com `'ana'` está aqui, e ela já tem o rowid, o **7**. A consulta só pede `id`, que é o rowid.")
        case .indexLeaf: lang.t("The first entry with `'ana'` is here. It holds only the name and the rowid, **7**. The rest of the row is in the table.", "A primeira entrada com `'ana'` está aqui. Ela só tem o nome e o rowid, o **7**. O resto da linha está na tabela.")
        case .entry(let id) where route == .covering: lang.t("The next entry is in the same leaf and also has `'ana'`: rowid **\(id)**.", "A entrada seguinte está na mesma folha e também tem `'ana'`: rowid **\(id)**.")
        case .entry(let id): lang.t("Back to the index, whose leaf is still in hand. The next entry also has `'ana'`: rowid **\(id)**, and another descent.", "De volta ao índice, com a folha ainda na mão. A entrada seguinte também tem `'ana'`: rowid **\(id)**, e mais uma descida.")
        case .tableRoot(let id): lang.t("With the rowid, a descent from the table's root: \(id) is \(id > 11 ? "above 11, so it goes to the last child" : "between 5 and 11, so it goes to the middle child").", "Com o rowid, uma descida desde a raiz da tabela: o \(id) \(id > 11 ? "passa de 11, então vai para o último filho" : "fica entre 5 e 11, então vai para o filho do meio").")
        case .row(let id, let page): lang.t("Row \(id) is on page \(page). The query gets every column it asked for.", "A linha \(id) está na página \(page). A consulta recebe todas as colunas que pediu.")
        case .past: lang.t("The next entry has `'bia'`. The index is sorted, so no other `'ana'` can come after it, and the search stops.", "A entrada seguinte tem `'bia'`. O índice está em ordem, então nenhuma outra `'ana'` pode vir depois, e a busca para.")
        case .scanRoot: lang.t("Without an index, nothing in the table says where the `'ana'` rows are. The scan starts at the root and will read every leaf.", "Sem índice, nada na tabela diz onde estão as `'ana'`. A varredura começa na raiz e vai ler todas as folhas.")
        case .scanLeaf(let page, nil): lang.t("Page \(page) has no `'ana'`, but only reading it could tell.", "A página \(page) não tem nenhuma `'ana'`, mas só lendo dá para saber.")
        case .scanLeaf(let page, let id?): lang.t("Page \(page) has one: row \(id).", "A página \(page) tem uma: a linha \(id).")
        case .end: ending
        }
    }

    private var ending: String {
        switch route {
        case .both: lang.t("**Six** pages for two rows. In a table of a million rows, 10,000 rows found this way cost 9,564 pages, nearly one for each.", "**Seis** páginas para duas linhas. Numa tabela de um milhão, 10.000 linhas achadas assim custam 9.564 páginas, quase uma para cada.")
        case .covering: lang.t("**Two** pages, both of the index. In a table of a million rows, the same 10,000 rows cost 27 pages: their entries are neighbours.", "**Duas** páginas, as duas do índice. Numa tabela de um milhão, as mesmas 10.000 linhas custam 27 páginas: as entradas delas são vizinhas.")
        case .scan: lang.t("**Four** pages, fewer than through the index: this table is tiny. With a million rows the scan reads about 24,400 pages, whatever the query looks for.", "**Quatro** páginas, menos do que pelo índice: esta tabela é minúscula. Com um milhão de linhas, a varredura lê umas 24.400, procure o que procurar.")
        }
    }
}

/// The index and the table in a single scene, side by side or one above the other. The rowid found
/// in the index walks to the row in the table.
private struct RouteStaging {
    let route: IndexRoute
    let step: Int
    let wide: Bool
    let lang: AppLanguage

    private static let entry: CGFloat = 54
    private static let gap: CGFloat = 11
    private static let inset: CGFloat = 4
    private static let height: CGFloat = 31
    private static let pitch: CGFloat = 74
    private static let title: CGFloat = 38
    private static let indexWidth = leaf(3) + gap + leaf(2)
    private static let tableWidth = 3 * leaf(2) + 2 * gap
    private static let tree = title + pitch + height + 30

    private static func leaf(_ rows: Int) -> CGFloat { CGFloat(rows) * entry + 2 * inset }

    static func size(wide: Bool) -> CGSize {
        wide ? CGSize(width: indexWidth + 44 + tableWidth, height: tree) : CGSize(width: tableWidth, height: 2 * tree)
    }

    private var current: IndexRoute.Step { route.steps[step] }
    private var origin: (index: CGPoint, table: CGPoint) {
        wide ? (.zero, CGPoint(x: Self.indexWidth + 44, y: 0)) : (CGPoint(x: (Self.tableWidth - Self.indexWidth) / 2, y: 0), CGPoint(x: 0, y: Self.tree))
    }

    var scene: StageScene {
        var scene = StageScene()
        let origin = origin
        tree(&scene, prefix: "i", at: origin.index, width: Self.indexWidth, name: lang.t("index on name", "índice pelo nome"), root: IndexRoute.indexRoot, leaves: IndexRoute.indexLeaves,
             tints: (PagePalette.color(.indexInterior), PagePalette.color(.indexLeaf)), off: route == .scan)
        tree(&scene, prefix: "t", at: origin.table, width: Self.tableWidth, name: lang.t("table", "tabela"), root: IndexRoute.tableRoot, leaves: IndexRoute.tableLeaves,
             tints: (PagePalette.color(.tableInterior), PagePalette.color(.tableLeaf)), off: route == .covering)
        carry(&scene)
        return scene
    }

    /// The page this step reads or has in hand.
    private var here: Int? {
        switch current {
        case .entry, .past: 5
        case .end: nil
        default: current.visit
        }
    }

    private var found: Set<Int> {
        Set(route.steps.prefix(step + 1).compactMap { step in
            switch step {
            case .row(let id, _): id
            case .scanLeaf(_, let id): id
            case .indexLeaf where route == .covering: 7
            case .entry(let id) where route == .covering: id
            default: nil
            }
        })
    }

    private func tree(_ scene: inout StageScene, prefix: String, at origin: CGPoint, width: CGFloat, name: String, root: IndexRoute.Page, leaves: [IndexRoute.Page], tints: (Color, Color), off: Bool) {
        scene.labels.append(.init(id: prefix, text: name, at: CGPoint(x: origin.x + width / 2, y: origin.y + 9), tint: off ? Theme.tertiary : Theme.secondary))
        let count = max(root.rows.count, root.keys.count), rootWidth = root.keys.isEmpty ? Self.leaf(1) + 14 : CGFloat(count) * 26 + 30
        let top = CGRect(x: origin.x + (width - rootWidth) / 2, y: origin.y + Self.title, width: rootWidth, height: Self.height)
        scene.boxes.append(box(root, top, tints.0, off))
        for (i, row) in root.rows.enumerated() {
            scene.chips.append(chip(prefix, row, CGRect(x: top.midX - Self.entry / 2 + CGFloat(i) * Self.entry, y: top.minY + Self.inset, width: Self.entry, height: Self.height - 2 * Self.inset), tints.0, off))
        }
        for (i, key) in root.keys.enumerated() {
            let rect = CGRect(x: top.minX + 11 + CGFloat(i) * 32, y: top.minY + Self.inset, width: 22, height: Self.height - 2 * Self.inset)
            scene.chips.append(.init(id: "\(prefix)k\(key)", text: "\(key)", rect: rect, tint: tints.0, look: off ? .dim : .plain))
        }
        var x = origin.x
        for (i, page) in leaves.enumerated() {
            let rect = CGRect(x: x, y: top.minY + Self.pitch, width: Self.leaf(page.rows.count), height: Self.height)
            x += rect.width + Self.gap
            scene.boxes.append(box(page, rect, tints.1, off))
            for (j, row) in page.rows.enumerated() {
                scene.chips.append(chip(prefix, row, CGRect(x: rect.minX + Self.inset + CGFloat(j) * Self.entry + 1, y: rect.minY + Self.inset, width: Self.entry - 2, height: Self.height - 2 * Self.inset), tints.1, off))
            }
            let port = leaves.count == 2 ? [top.minX + 7, top.maxX - 7][i] : top.minX + 5.5 + CGFloat(i) * 32
            scene.links.append(.init(id: "\(prefix)\(page.number)", from: CGPoint(x: port, y: top.maxY), to: CGPoint(x: rect.midX, y: rect.minY), look: here == page.number && descended ? .lit : .child))
        }
    }

    /// The link only lights up when the step has just gone down it.
    private var descended: Bool {
        switch current {
        case .indexLeaf, .row, .scanLeaf: true
        default: false
        }
    }

    private func box(_ page: IndexRoute.Page, _ rect: CGRect, _ tint: Color, _ off: Bool) -> StageScene.Box {
        .init(id: "p\(page.number)", rect: rect, tint: tint, look: here == page.number ? .lit : off ? .dim : .plain, title: "\(page.number)")
    }

    private func chip(_ prefix: String, _ row: IndexRoute.Row, _ rect: CGRect, _ tint: Color, _ off: Bool) -> StageScene.Chip {
        let index = prefix == "i"
        let looking = switch current {
        case .indexLeaf: index && row.id == 7
        case .entry(let id): index && row.id == id
        case .past: index && row.id == 2
        case .row(let id, _): !index && row.id == id
        case .scanLeaf(_, let id): !index && row.id == id
        default: false
        }
        let kept = found.contains(row.id) && index == (route == .covering)
        return .init(id: "\(prefix)\(row.id)", text: index ? "\(row.name) \(row.id)" : "\(row.id) \(row.name)", rect: rect, tint: tint, look: looking || kept ? .lit : off ? .dim : .plain)
    }

    private func carry(_ scene: inout StageScene) {
        let id: Int, at: CGPoint
        switch current {
        case .indexLeaf where route == .both: (id, at) = (7, under(scene, "i7"))
        case .entry(let row) where route == .both: (id, at) = (row, under(scene, "i\(row)"))
        case .tableRoot(let row):
            let root = scene.boxes.first { $0.id == "p2" }!.rect
            (id, at) = (row, CGPoint(x: root.maxX + 22, y: root.midY))
        case .row(let row, _): (id, at) = (row, under(scene, "t\(row)"))
        default: return
        }
        scene.chips.append(.init(id: "carry\(id)", text: "\(id)", rect: CGRect(x: at.x - 13, y: at.y - 10, width: 26, height: 20), tint: Theme.warn, look: .lit))
    }

    private func under(_ scene: StageScene, _ chip: String) -> CGPoint {
        let rect = scene.chips.first { $0.id == chip }!.rect
        return CGPoint(x: rect.midX, y: rect.maxY + 17)
    }

    var spoken: String {
        let where_ = here.map { lang.t("On page \($0).", "Na página \($0).") } ?? ""
        return lang.t("An index of two leaves and a table of three. ", "Um índice de duas folhas e uma tabela de três. ") + where_
    }
}

/// What a query reads from an index on `(city, name)`.
nonisolated enum CompositeQuery: CaseIterable, Sendable {
    case city, cityAndName, name, cityRange

    struct Entry: Hashable, Sendable {
        let city: String
        let name: String
        let id: Int
    }

    static let entries = [("Natal", "ana", 7), ("Natal", "bia", 2), ("Natal", "eva", 11), ("Olinda", "ana", 31), ("Olinda", "caio", 18), ("Recife", "bia", 40)]
        .map { Entry(city: $0.0, name: $0.1, id: $0.2) }

    var condition: String {
        switch self {
        case .city: "city = 'Natal'"
        case .cityAndName: "city = 'Natal' AND name > 'b'"
        case .name: "name = 'ana'"
        case .cityRange: "city > 'N' AND name = 'ana'"
        }
    }

    /// The entries in the range the index reads; nil when it doesn't help.
    var band: Range<Int>? {
        switch self {
        case .city: 0..<3
        case .cityAndName: 1..<3
        case .name: nil
        case .cityRange: 0..<6
        }
    }

    var wanted: Set<Int> {
        switch self {
        case .city: [0, 1, 2]
        case .cityAndName: [1, 2]
        case .name, .cityRange: [0, 3]
        }
    }

    var plan: String {
        switch self {
        case .city: "SEARCH customer USING INDEX customer_city_name (city=?)"
        case .cityAndName: "SEARCH customer USING INDEX customer_city_name (city=? AND name>?)"
        case .name: "SCAN customer"
        case .cityRange: "SEARCH customer USING INDEX customer_city_name (city>?)"
        }
    }
}

private struct CompositeOrderFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var query = CompositeQuery.city

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 8) {
                FigureTitle("WHERE", color: TokenPalette.keyword, mono: true)
                Picker("WHERE", selection: $query) {
                    ForEach(CompositeQuery.allCases, id: \.self) { Text(verbatim: $0.condition).tag($0) }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .figureControls()
                .fixedSize()
            }
            entries
            LiveCode([query.plan], reserving: CompositeQuery.allCases.map { [$0.plan] })
            FigureNote(note(query), reserving: CompositeQuery.allCases.map(note), lines: .center)
                .frame(maxWidth: 540)
        }
        .animation(.smooth(duration: 0.35), value: query)
    }

    private var entries: some View {
        let height = 27 * scale.figureScale
        return HStack(alignment: .top, spacing: 10) {
            band(height)
            VStack(spacing: 3) {
                ForEach(CompositeQuery.entries.indices, id: \.self) { row($0).frame(height: height) }
            }
        }
        .frame(maxWidth: 380 * scale.figureScale)
    }

    /// The piece of the index the query reads, a bar that slides beside the entries.
    private func band(_ height: CGFloat) -> some View {
        let range = query.band ?? 0..<0, pitch = height + 3
        return ZStack(alignment: .top) {
            Capsule().fill(Theme.hairline).frame(width: 5, height: CGFloat(CompositeQuery.entries.count) * pitch - 3)
            Capsule().fill(Theme.warn)
                .frame(width: 5, height: max(CGFloat(range.count) * pitch - 3, 0))
                .offset(y: CGFloat(range.lowerBound) * pitch)
        }
        .accessibilityHidden(true)
    }

    private func row(_ i: Int) -> some View {
        let entry = CompositeQuery.entries[i], read = query.band?.contains(i) ?? false, wanted = query.wanted.contains(i)
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous), tint = PagePalette.color(.indexLeaf)
        return HStack(spacing: 0) {
            text(entry.city).frame(maxWidth: .infinity, alignment: .leading)
            text(entry.name).frame(maxWidth: .infinity, alignment: .leading)
            text("\(entry.id)").frame(width: 34 * scale.figureScale, alignment: .leading)
            Text(status(read, wanted))
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: wanted ? .semibold : .regular))
                .foregroundStyle(wanted ? Theme.warn : Theme.secondary)
                .frame(width: 84 * scale.figureScale, alignment: .trailing)
        }
        .padding(.horizontal, 9)
        .frame(maxHeight: .infinity)
        .background((wanted ? Theme.warn : tint).opacity(wanted ? 0.22 : read ? 0.16 : 0.06), in: shape)
        .overlay(shape.strokeBorder((wanted ? Theme.warn : tint).opacity(wanted ? 0.9 : read ? 0.6 : 0.2)))
        .accessibilityElement(children: .combine)
    }

    private func status(_ read: Bool, _ wanted: Bool) -> String {
        switch (read, wanted) {
        case (true, true): lang.t("read, matches", "lida, serve")
        case (true, false): lang.t("read in vain", "lida à toa")
        case (false, true): lang.t("matches", "serve")
        case (false, false): ""
        }
    }

    private func text(_ string: String) -> some View {
        Text(verbatim: string).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, design: .monospaced)).foregroundStyle(Theme.text).lineLimit(1)
    }

    private func note(_ query: CompositeQuery) -> String {
        switch query {
        case .city: lang.t("The three Natal entries are neighbours. The search lands on the first and walks until the city changes.", "As três entradas de Natal são vizinhas. A busca cai na primeira e anda até a cidade mudar.")
        case .cityAndName: lang.t("Within Natal the names are in order, so the search starts past `'b'` and reads only what it returns.", "Dentro de Natal os nomes estão em ordem, então a busca já começa depois de `'b'` e só lê o que devolve.")
        case .name: lang.t("The two `'ana'` are far apart, one in each city. No single band holds them, so SQLite ignores the index and reads the table.", "As duas `'ana'` estão longe uma da outra, uma em cada cidade. Nenhuma faixa junta as duas, então o SQLite ignora o índice e lê a tabela.")
        case .cityRange: lang.t("Several cities come after `'N'`, and the names start over in each one. The band is everything from there on, and the name only filters.", "Várias cidades vêm depois de `'N'`, e os nomes recomeçam em cada uma. A faixa é tudo dali em diante, e o nome só filtra.")
        }
    }
}
