import LearnCore
import LearnUI
import PieceUI
import SwiftUI

/// Quanto custa uma página: o tamanho dela, o lugar das células e os bytes de uma linha.
enum PageCostFigures: String, FigureGroup {
    case size = "page-size-tradeoff"
    case life = "slotted-page-life"
    case record = "record-builder"

    var body: some View {
        switch self {
        case .size: PageSizeFigure()
        case .life: PageLifeFigure()
        case .record: RecordBuilderFigure()
        }
    }
}

/// A mesma tabela de um milhão de linhas gravada pelo `sqlite3` em cinco tamanhos de página.
nonisolated struct PageSizeCost: Identifiable, Sendable {
    let id: Int
    /// Páginas da raiz até a linha.
    let levels: Int
    let fileBytes: Int
    let rowsPerLeaf: Int

    var bytesPerLookup: Int { id * levels }

    static let rows = 1_000_000
    static let all = [
        PageSizeCost(id: 512, levels: 5, fileBytes: 104_530_432, rowsPerLeaf: 5),
        PageSizeCost(id: 1024, levels: 4, fileBytes: 103_444_480, rowsPerLeaf: 10),
        PageSizeCost(id: 4096, levels: 3, fileBytes: 99_893_248, rowsPerLeaf: 41),
        PageSizeCost(id: 16_384, levels: 3, fileBytes: 98_533_376, rowsPerLeaf: 166),
        PageSizeCost(id: 65_536, levels: 2, fileBytes: 98_172_928, rowsPerLeaf: 668),
    ]
}

/// As páginas que uma busca atravessa, com a área na proporção dos bytes, e o que cada tamanho custa.
private struct PageSizeFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var size = 4096
    private static let stage = CGSize(width: 250, height: 118)

    private var cost: PageSizeCost { PageSizeCost.all.first { $0.id == size }! }

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 10) {
                FigureNote(lang.t("Page size", "Tamanho da página")).fixedSize()
                FigurePicker(label: lang.t("Page size", "Tamanho da página"), selection: $size, options: PageSizeCost.all.map { ($0.id, lang.number($0.id)) })
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 30) {
                    path.frame(width: 250 * scale.figureScale, height: 118 * scale.figureScale)
                    bars.frame(minWidth: 330, idealWidth: 330, maxWidth: .infinity)
                }
                VStack(spacing: 14) {
                    path
                    bars
                }
            }
            FigureNote(note(size), reserving: PageSizeCost.all.map { note($0.id) }, lines: .center).frame(maxWidth: 560)
        }
        .animation(.smooth(duration: 0.4), value: size)
    }

    private var path: some View { StageView(scene: scene, size: Self.stage, growth: 1.1, spoken: spoken) }

    private var bars: some View {
        VStack(spacing: 9) {
            bar(lang.t("pages read per lookup", "páginas lidas por busca"), \.levels) { "\($0)" }
            bar(lang.t("bytes read per lookup", "bytes lidos por busca"), \.bytesPerLookup) { lang.number($0) }
            bar(lang.t("bytes written per change", "bytes gravados por mudança"), \.id, tint: Theme.warn) { lang.number($0) }
            bar(lang.t("size of the file", "tamanho do arquivo"), \.fileBytes, tint: Theme.tertiary) { megabytes($0) }
        }
    }

    private var scene: StageScene {
        var scene = StageScene()
        // Lado na raiz do tamanho: a área de cada quadrado é que está na proporção.
        let side = 92 * (Double(size) / 65_536).squareRoot(), gap = 28.0, middle = 50.0
        let left = (Self.stage.width - side * Double(cost.levels) - gap * Double(cost.levels - 1)) / 2
        func square(_ level: Int) -> CGRect { CGRect(x: left + Double(level) * (side + gap), y: middle - side / 2, width: side, height: side) }
        for level in 0..<cost.levels {
            let leaf = level == cost.levels - 1, rect = square(level)
            // A folha é a mesma forma em todos os tamanhos; os níveis de cima é que somem.
            scene.boxes.append(.init(id: leaf ? "leaf" : "level\(level)", rect: rect, tint: PagePalette.color(leaf ? .tableLeaf : .tableInterior)))
            if level > 0 { scene.links.append(.init(id: "link\(level)", from: CGPoint(x: rect.minX - gap + 3, y: middle), to: CGPoint(x: rect.minX - 3, y: middle))) }
        }
        scene.labels = [
            .init(id: "root", text: lang.t("root", "raiz"), at: CGPoint(x: square(0).midX, y: middle + side / 2 + 11), tint: PagePalette.color(.tableInterior)),
            .init(id: "leafName", text: lang.t("leaf", "folha"), at: CGPoint(x: square(cost.levels - 1).midX, y: middle + side / 2 + 11), tint: PagePalette.color(.tableLeaf)),
        ]
        return scene
    }

    private var spoken: String {
        lang.t("\(lang.many(cost.levels, "page", "pages", "página", "páginas")) of \(lang.number(size)) bytes from the root to the row", "\(lang.many(cost.levels, "page", "pages", "página", "páginas")) de \(lang.number(size)) bytes da raiz até a linha")
    }

    private func bar(_ name: String, _ value: KeyPath<PageSizeCost, Int>, tint: Color = PagePalette.cells, text: (Int) -> String) -> some View {
        let largest = PageSizeCost.all.map { $0[keyPath: value] }.max()!
        return VStack(spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                FigureNote(name)
                Spacer(minLength: 8)
                FigureTitle(text(cost[keyPath: value])).fixedSize().monospacedDigit().contentTransition(.numericText())
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.selection)
                    Capsule().fill(tint).frame(width: max(proxy.size.width * CGFloat(cost[keyPath: value]) / CGFloat(largest), 3))
                }
            }
            .frame(height: 7)
        }
        .accessibilityElement(children: .combine)
    }

    private func megabytes(_ bytes: Int) -> String {
        (Double(bytes) / 1_000_000).formatted(.number.precision(.fractionLength(1)).locale(lang.locale)) + " MB"
    }

    private func note(_ size: Int) -> String {
        switch size {
        case 512: lang.t("Only 5 rows fit in a leaf. The tree has 5 levels, and each one is a trip to the disk.", "Só 5 linhas cabem numa folha. A árvore tem 5 níveis, e cada um é uma viagem ao disco.")
        case 1024: lang.t("SQLite's default until 2016: 10 rows in a leaf and 4 levels.", "O padrão do SQLite até 2016: 10 linhas numa folha e 4 níveis.")
        case 4096: lang.t("The default today: 41 rows in a leaf and 3 levels. A change writes one block of the disk.", "O padrão de hoje: 41 linhas numa folha e 3 níveis. Uma mudança grava um bloco do disco.")
        case 16_384: lang.t("With 166 rows in a leaf there are still 3 levels. It costs 4 times more per change and saves no trip.", "Com 166 linhas numa folha ainda são 3 níveis. Custa 4 vezes mais por mudança e não economiza viagem nenhuma.")
        default: lang.t("With 668 rows in a leaf, 2 levels are enough. One trip less than with 4,096, for 16 times more bytes per change.", "Com 668 linhas numa folha bastam 2 níveis. Uma viagem a menos que com 4.096, por 16 vezes mais bytes em cada mudança.")
        }
    }
}

/// O fim de uma folha de `customer(id INTEGER PRIMARY KEY, name TEXT)` enquanto linhas entram e saem.
nonisolated struct PageLife: Equatable, Sendable {
    enum Database: Hashable, CaseIterable, Sendable { case sqlite, pocket }

    enum Change: Equatable, Sendable {
        case insert(Int, String), delete(Int)

        var sql: String {
            switch self {
            case .insert(let id, let name): "INSERT INTO customer VALUES (\(id), '\(name)')"
            case .delete(let id): "DELETE FROM customer WHERE id = \(id)"
            }
        }
    }

    struct Cell: Identifiable, Equatable, Sendable {
        let id: Int
        let name: String
        var offset: Int
        /// Tamanho do registro, rowid, os três bytes do cabeçalho (o id vai como NULL) e o texto ASCII.
        var size: Int { 5 + name.utf8.count }
    }

    struct Hole: Equatable, Sendable {
        var offset: Int
        var size: Int
    }

    static let story: [Change] = [
        .insert(2, "Ana"), .insert(7, "Bia"), .insert(4, "Caio"), .insert(5, "Davi"),
        .delete(7), .insert(9, "Leo"), .delete(4), .insert(6, "Bo"), .delete(5),
    ]

    let database: Database
    /// Na ordem da chave, que é a dos ponteiros.
    private(set) var cells: [Cell] = []
    private(set) var holes: [Hole] = []
    /// Sobras com menos de 4 bytes: um buraco anotado gasta 4, dois do próximo e dois do tamanho.
    private(set) var fragments: [Hole] = []
    private(set) var contentStart = 4096
    /// As linhas que o último passo mudou de lugar.
    private(set) var movedNow: [Int] = []
    private(set) var movedBytes = 0

    init(_ database: Database) { self.database = database }

    var fragmentBytes: Int { fragments.reduce(0) { $0 + $1.size } }

    mutating func apply(_ change: Change) {
        movedNow = []
        switch change {
        case .insert(let id, let name):
            var cell = Cell(id: id, name: name, offset: 0)
            cell.offset = place(cell.size)
            cells.insert(cell, at: cells.firstIndex { $0.id > id } ?? cells.count)
        case .delete(let id):
            let cell = cells.remove(at: cells.firstIndex { $0.id == id }!)
            switch database {
            case .pocket: compact()
            case .sqlite where cell.offset == contentStart: contentStart += cell.size
            case .sqlite: holes.append(Hole(offset: cell.offset, size: cell.size))
            }
        }
    }

    private mutating func place(_ size: Int) -> Int {
        if let i = holes.firstIndex(where: { $0.size >= size }) {
            let hole = holes[i], rest = hole.size - size
            guard rest < 4 else {
                holes[i].size = rest
                return hole.offset + rest
            }
            holes.remove(at: i)
            if rest > 0 { fragments.append(Hole(offset: hole.offset + size, size: rest)) }
            return hole.offset
        }
        contentStart -= size
        return contentStart
    }

    /// O `removeCell` das peças regrava as células encostadas no fim, na ordem da chave.
    private mutating func compact() {
        contentStart = 4096
        for i in cells.indices {
            contentStart -= cells[i].size
            guard cells[i].offset != contentStart else { continue }
            cells[i].offset = contentStart
            movedNow.append(cells[i].id)
            movedBytes += cells[i].size
        }
    }

    /// A folha depois de cada passo da história.
    static func pages(_ database: Database) -> [PageLife] {
        var page = PageLife(database)
        return story.map { change in
            page.apply(change)
            return page
        }
    }
}

private struct PageLifeFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var database = PageLife.Database.sqlite
    private static let size = CGSize(width: 388, height: 174)

    var body: some View {
        let pages = PageLife.pages(database)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Database", "Banco"), selection: $database, options: [(.sqlite, "SQLite"), (.pocket, lang.t("Pocket database", "Banco de bolso"))])
            FigureSteps(notes: PageLife.story.indices.map { note($0, database) }, tallest: [7], pace: .milliseconds(2400)) { step in
                let page = pages[step]
                VStack(spacing: 12) {
                    LiveCode([PageLife.story[step].sql], reserving: PageLife.story.map { [$0.sql] })
                    StageView(scene: scene(page, step), size: Self.size, growth: 1.5, spoken: spoken(page))
                    FlowLayout(spacing: 6) {
                        ValueChip(name: lang.t("cells", "células"), value: "\(page.cells.count)", tint: PagePalette.header)
                        ValueChip(name: lang.t("cells start at", "células a partir de"), value: "\(page.contentStart)", tint: PagePalette.header)
                        ValueChip(name: lang.t("first hole", "primeiro buraco"), value: "\(page.holes.first?.offset ?? 0)", tint: PagePalette.header)
                        ValueChip(name: lang.t("fragments", "fragmentos"), value: "\(page.fragmentBytes)", tint: PagePalette.header)
                        ValueChip(name: lang.t("bytes moved", "bytes movidos"), value: "\(page.movedBytes)", tint: page.movedBytes == 0 ? Theme.pass : Theme.fail)
                    }
                    .monospacedDigit()
                }
            }
        }
        .animation(.smooth(duration: 0.4), value: database)
    }

    /// Um byte da página, nos últimos 46 dela.
    private func x(_ offset: Int) -> CGFloat { 10 + CGFloat(offset - 4050) * 8 }

    private func scene(_ page: PageLife, _ step: Int) -> StageScene {
        var scene = StageScene()
        let top: CGFloat = 26, row: CGFloat = 104, height: CGFloat = 30
        let changed: Int? = if case .insert(let id, _) = PageLife.story[step] { id } else { nil }
        scene.boxes = [
            .init(id: "page", rect: CGRect(x: 1, y: 1, width: Self.size.width - 2, height: Self.size.height - 2), tint: Theme.tertiary),
        ]
        scene.chips.append(.init(id: "header", text: "0–7", rect: CGRect(x: 10, y: top, width: 58, height: 24), tint: PagePalette.header))
        for (i, cell) in page.cells.enumerated() {
            let pointer = CGRect(x: 78 + CGFloat(i) * 50, y: top, width: 46, height: 24)
            let place = CGRect(x: x(cell.offset), y: row, width: CGFloat(cell.size) * 8, height: height).insetBy(dx: 1, dy: 0)
            let look: StageScene.Chip.Look = page.movedNow.contains(cell.id) ? .lit : cell.id == changed ? .fresh : .plain
            scene.chips.append(.init(id: "pointer\(cell.id)", text: "\(cell.offset)", rect: pointer, tint: PagePalette.pointers, look: look))
            scene.chips.append(.init(id: "cell\(cell.id)", text: "\(cell.id) \(cell.name)", rect: place, tint: PagePalette.cells, look: look))
            scene.links.append(.init(id: "link\(cell.id)", from: CGPoint(x: pointer.midX, y: pointer.maxY), to: CGPoint(x: place.midX, y: place.minY), look: look == .plain ? .child : .lit))
            scene.labels.append(.init(id: "offset\(cell.id)", text: "\(cell.offset)", at: CGPoint(x: place.midX, y: row + height + 9), tint: Theme.secondary))
        }
        for hole in page.holes {
            let place = CGRect(x: x(hole.offset), y: row, width: CGFloat(hole.size) * 8, height: height).insetBy(dx: 1, dy: 0)
            scene.boxes.append(.init(id: "hole\(hole.offset)", rect: place, tint: Theme.warn, look: .empty))
            scene.labels.append(.init(id: "size\(hole.offset)", text: lang.t("\(hole.size) free", "\(hole.size) livres"), at: CGPoint(x: place.midX, y: place.midY), tint: Theme.warn))
        }
        for rest in page.fragments {
            let place = CGRect(x: x(rest.offset), y: row, width: CGFloat(rest.size) * 8, height: height).insetBy(dx: 1, dy: 0)
            scene.boxes.append(.init(id: "rest\(rest.offset)", rect: place, tint: Theme.warn, look: .empty))
            scene.labels.append(.init(id: "restsize\(rest.offset)", text: "\(rest.size)", at: CGPoint(x: place.midX, y: place.midY), tint: Theme.warn))
        }
        scene.labels += [
            .init(id: "headerName", text: lang.t("header", "cabeçalho"), at: CGPoint(x: 39, y: 15), tint: PagePalette.header),
            .init(id: "pointersName", text: lang.t("cell pointers", "ponteiros"), at: CGPoint(x: lang == .pt ? 107 : 115, y: 15), tint: PagePalette.pointers),
            .init(id: "cellsName", text: lang.t("cells, up to byte 4095", "células, até o byte 4095"), at: CGPoint(x: lang == .pt ? 312 : 316, y: 163), tint: PagePalette.cells),
            .init(id: "free", text: lang.t("free space", "espaço livre"), at: CGPoint(x: 50, y: 163), tint: Theme.secondary),
        ]
        return scene
    }

    private func note(_ step: Int, _ database: PageLife.Database) -> String {
        let pocket = database == .pocket
        switch step {
        case 0: return lang.t("Row 2 goes at the very end of the page, and its pointer right after the header.", "A linha 2 vai bem no fim da página, e o ponteiro dela, logo depois do cabeçalho.")
        case 1: return lang.t("Row 7 takes the 8 bytes before row 2. Its key is larger, so its pointer goes last.", "A 7 ocupa os 8 bytes antes da 2. A chave dela é maior, então o ponteiro vai por último.")
        case 2: return lang.t("Row 4 goes before row 7, where there was room, and its pointer goes in the middle. One pointer moves 2 bytes; **no row moves**.", "A 4 vai antes da 7, onde havia lugar, e o ponteiro dela entra no meio. Um ponteiro anda 2 bytes; **nenhuma linha se move**.")
        case 3: return lang.t("The pointers read 2, 4, 5, 7, in key order. The cells are in the order they arrived.", "Os ponteiros dão 2, 4, 5, 7, na ordem da chave. As células estão na ordem em que chegaram.")
        case 4: return pocket
            ? lang.t("Row 7 leaves, and the pocket database closes the hole at once: rows 4 and 5 move, **18 bytes**, and their pointers change.", "Sai a 7, e o banco de bolso fecha o buraco na hora: as linhas 4 e 5 andam, **18 bytes**, e os ponteiros delas mudam.")
            : lang.t("Row 7 leaves. SQLite removes the pointer and notes in the header where the **hole** of 8 bytes starts. Nothing moves.", "Sai a 7. O SQLite tira o ponteiro e anota no cabeçalho onde começa o **buraco** de 8 bytes. Nada se move.")
        case 5: return pocket
            ? lang.t("Row 9 goes before the others, as every new row does.", "A 9 vai antes das outras, como toda linha nova.")
            : lang.t("Row 9 has 8 bytes and fits the hole exactly.", "A 9 tem 8 bytes e cabe exatamente no buraco.")
        case 6: return pocket
            ? lang.t("Row 4 leaves, and rows 5 and 9 move: 17 more bytes.", "Sai a 4, e as linhas 5 e 9 andam: mais 17 bytes.")
            : lang.t("Row 4 leaves a hole of 9 bytes.", "A 4 deixa um buraco de 9 bytes.")
        case 7: return pocket
            ? lang.t("Row 6 goes before the others.", "A 6 vai antes das outras.")
            : lang.t("Row 6 has 7 bytes and goes in the hole of 9. The 2 left over are too few to note as a hole, which takes 4: they count as a **fragment**.", "A 6 tem 7 bytes e entra no buraco de 9. Os 2 que sobram são poucos para anotar como buraco, que gasta 4: contam como **fragmento**.")
        default: return pocket
            ? lang.t("Row 5 leaves, and 15 more bytes move. That makes **50 in three deletes**, and no hole is ever left.", "Sai a 5, e mais 15 bytes andam. São **50 em três remoções**, e nunca sobra um buraco.")
            : lang.t("Row 5 was the first of the cells, so the free space just grows by 9 bytes. In three deletes, **no row has moved**.", "A 5 era a primeira das células, então o espaço livre só cresce 9 bytes. Em três remoções, **nenhuma linha andou**.")
        }
    }

    private func spoken(_ page: PageLife) -> String {
        let cells = page.cells.map { lang.t("row \($0.id), \($0.name), at \($0.offset)", "linha \($0.id), \($0.name), em \($0.offset)") }.joined(separator: "; ")
        let holes = page.holes.map { lang.t("; a hole of \($0.size) bytes at \($0.offset)", "; um buraco de \($0.size) bytes em \($0.offset)") }.joined()
        return lang.t("In pointer order: ", "Na ordem dos ponteiros: ") + cells + holes
    }
}

/// O registro que o aluno monta, com a conta do formato para cada valor.
nonisolated struct BuiltRecord: Equatable, Sendable {
    enum Value: Hashable, Sendable {
        case null, int(Int), real(Double), text(String)

        /// O tipo serial: o menor tamanho em que o número cabe; 0 e 1 não gastam byte nenhum.
        var type: Int {
            switch self {
            case .null: 0
            case .int(0): 8
            case .int(1): 9
            case .int(let n): [(1, 1), (2, 2), (3, 3), (4, 4), (5, 6), (6, 8)].first { n >= -(1 << (8 * $0.1 - 1)) && n <= (1 << (8 * $0.1 - 1)) - 1 }!.0
            case .real: 7
            case .text(let text): 13 + 2 * text.utf8.count
            }
        }

        var bytes: [UInt8] {
            switch self {
            case .null, .int(0), .int(1): []
            case .int(let n): ByteMath.bigEndian(n, size: [0, 1, 2, 3, 4, 6, 8][type])
            case .real(let x): withUnsafeBytes(of: x.bitPattern.bigEndian) { Array($0) }
            case .text(let text): Array(text.utf8)
            }
        }
    }

    var points = Value.int(127)
    var nameLength = 3
    var active = true

    static let points: [Value] = [.null, .int(0), .int(1), .int(127), .int(128), .int(40_000), .real(2.5)]
    static let columns = ["id", "points", "name", "active"]
    static let longestName = 70

    var name: String { String((0..<nameLength).map { "abcdefghijklmnopqrstuvwxyz"[$0 % 26] }) }
    var values: [Value] { [.null, points, .text(name), .int(active ? 1 : 0)] }

    /// O tipo de cada coluna, já em varint.
    var types: [[UInt8]] { values.map { $0.type < 128 ? [UInt8($0.type)] : [UInt8($0.type >> 7 | 128), UInt8($0.type & 127)] } }
    var headerSize: Int { 1 + types.joined().count }
    var bodySize: Int { values.reduce(0) { $0 + $1.bytes.count } }
    var bytes: [UInt8] { [UInt8(headerSize)] + types.joined() + values.flatMap(\.bytes) }

    /// Onde a coluna começa no registro: o cabeçalho e os valores antes dela.
    func offset(of column: Int) -> Int { headerSize + values[..<column].reduce(0) { $0 + $1.bytes.count } }
}

private nonisolated extension String {
    subscript(_ index: Int) -> Character { self[self.index(startIndex, offsetBy: index)] }
}

private struct RecordBuilderFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var record = BuiltRecord()
    @State private var column = 3
    private let tints = [Theme.secondary, PagePalette.cells, TokenPalette.string, TokenPalette.keyword]

    var body: some View {
        VStack(spacing: 16) {
            controls
            VStack(alignment: .leading, spacing: 14) {
                strip(lang.t("Header: \(lang.many(record.headerSize, "byte", "bytes", "byte", "bytes"))", "Cabeçalho: \(lang.many(record.headerSize, "byte", "bytes", "byte", "bytes"))"),
                      [ByteField([ByteMath.hex(record.headerSize)], name: lang.t("size", "tamanho"))]
                          + BuiltRecord.columns.indices.map { i in
                              ByteField(record.types[i].map(ByteMath.hex), name: BuiltRecord.columns[i], note: lang.t("type \(record.values[i].type)", "tipo \(record.values[i].type)"), tint: i <= column ? tints[i] : nil)
                          })
                strip(lang.t("Values: \(lang.many(record.bodySize, "byte", "bytes", "byte", "bytes"))", "Valores: \(lang.many(record.bodySize, "byte", "bytes", "byte", "bytes"))"),
                      BuiltRecord.columns.indices.filter { !record.values[$0].bytes.isEmpty }.map { i in
                          ByteField(shown(record.values[i].bytes), name: BuiltRecord.columns[i], note: lang.many(record.values[i].bytes.count, "byte", "bytes", "byte", "bytes"), tint: i <= column ? tints[i] : nil)
                      })
            }
            .frame(maxWidth: .infinity, minHeight: 0, alignment: .leading)
            VStack(spacing: 8) {
                HStack(spacing: 10) {
                    FigureNote(lang.t("Read the column", "Ler a coluna")).fixedSize()
                    FigurePicker(label: lang.t("Read the column", "Ler a coluna"), selection: $column, options: BuiltRecord.columns.enumerated().map { ($0, $1) })
                }
                FigureNote(reading, reserving: [longestReading], lines: .center)
            }
        }
        .frame(maxWidth: 600 * scale.figureScale)
        .animation(.smooth(duration: 0.3), value: record)
    }

    private var controls: some View {
        FlowLayout(spacing: 14) {
            HStack(spacing: 6) {
                FigureTitle("points", color: tints[1], mono: true)
                Picker("points", selection: $record.points) {
                    ForEach(BuiltRecord.points, id: \.self) { Text(verbatim: literal($0)).tag($0) }
                }
                .labelsHidden()
                .fixedSize()
            }
            HStack(spacing: 6) {
                FigureTitle("name", color: tints[2], mono: true)
                Slider(value: Binding(get: { Double(record.nameLength) }, set: { record.nameLength = Int($0.rounded()) }), in: 0...Double(BuiltRecord.longestName))
                    .frame(width: 110)
                    .accessibilityLabel(lang.t("letters in name", "letras em name"))
                Stepper(value: $record.nameLength, in: 0...BuiltRecord.longestName) {
                    FigureNote(lang.many(record.nameLength, "letter", "letters", "letra", "letras"), color: Theme.text, reserving: [lang.t("70 letters", "70 letras")]).monospacedDigit().fixedSize()
                }
                .accessibilityLabel(lang.t("letters in name", "letras em name"))
                .accessibilityValue("\(record.nameLength)")
                // 57 é o último tamanho cujo tipo cabe em 1 byte.
                ForEach([3, 57, 58], id: \.self) { letters in
                    Button("\(letters)") { record.nameLength = letters }.disabled(record.nameLength == letters)
                }
            }
            Toggle(isOn: $record.active) { FigureTitle("active", color: tints[3], mono: true) }.toggleStyle(.checkbox)
        }
        .controlSize(.small)
    }

    private func strip(_ title: String, _ fields: [ByteField]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            FigureTitle(title).monospacedDigit().contentTransition(.numericText())
            ByteStrip(fields, side: 24)
        }
    }

    /// Um nome comprido mostra o começo e o fim: a conta do tamanho está na nota embaixo dele.
    private func shown(_ bytes: [UInt8]) -> [String] {
        let hex = bytes.map(ByteMath.hex)
        return hex.count > 10 ? hex.prefix(6) + ["…"] + hex.suffix(2) : hex
    }

    private func literal(_ value: BuiltRecord.Value) -> String {
        switch value {
        case .null: "NULL"
        case .int(let n): "\(n)"
        case .real(let x): "\(x)"
        case .text(let text): "'\(text)'"
        }
    }

    private var reading: String { reading(column, record) }

    private var longestReading: String {
        var record = BuiltRecord()
        record.points = .real(2.5)
        record.nameLength = BuiltRecord.longestName
        return reading(3, record)
    }

    private func reading(_ column: Int, _ record: BuiltRecord) -> String {
        let name = BuiltRecord.columns[column]
        guard column > 0 else {
            return lang.t("`id` is the rowid, already in the cell before the record. Its type is 0 and it has no byte here.", "O `id` é o rowid, que já está na célula antes do registro. O tipo dele é 0, e aqui ele não tem byte nenhum.")
        }
        let sizes = ["\(record.headerSize)"] + record.values[..<column].map { "\($0.bytes.count)" }
        let sum = sizes.joined(separator: " + ") + " = \(record.offset(of: column))"
        guard !record.values[column].bytes.isEmpty else {
            return lang.t("Type \(record.values[column].type) already is the value of `\(name)`. To know which type is its own, you still read the \(column) before it.",
                          "O tipo \(record.values[column].type) já é o valor de `\(name)`. Para saber qual é o tipo dela, ainda é preciso ler \(column == 1 ? "o anterior" : "os \(column) anteriores").")
        }
        return lang.t("`\(name)` starts at byte \(sum): the header, plus the size of each value before it.", "`\(name)` começa no byte \(sum): o cabeçalho, mais o tamanho de cada valor antes dela.")
    }
}
