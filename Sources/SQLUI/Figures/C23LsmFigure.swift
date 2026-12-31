import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The chapter's toy LSM-tree with each key in a column: reading is going down a column, compacting
/// is going through all of them.
struct LsmFigure: View {
    enum Job { case read, write, compact }
    enum Shape { case asIs, compacted, early }

    @Environment(\.appLanguage) private var lang
    @State private var job = Job.read
    @State private var key = 5
    @State private var shape = Shape.asIs

    var body: some View {
        let frames = switch job {
        case .read: reading
        case .write: writing
        case .compact: compacting
        }
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigurePicker(label: lang.t("Operation", "Operação"), selection: $job, options: [
                    (.read, lang.t("read", "ler")), (.write, lang.t("write and flush", "gravar e flush")), (.compact, lang.t("compact", "compactar")),
                ])
                if job == .read {
                    FigurePicker(label: lang.t("Key", "Chave"), selection: $key, options: [3, 5, 2, 10, 999].map { ($0, ToyLSM.name($0)) })
                    FigurePicker(label: lang.t("The tree", "A árvore"), selection: $shape, options: [
                        (.asIs, lang.t("before compaction", "antes da compaction")), (.compacted, lang.t("after", "depois")),
                        (.early, lang.t("tombstone dropped too early", "lápide jogada fora cedo")),
                    ])
                }
            }
            FigureSteps(notes: frames.map(\.note), pace: .milliseconds(job == .compact ? 1900 : 2600)) { step in
                VStack(spacing: 14) {
                    LsmStage(frame: frames[step], keys: Array(1...16) + [20] + (job == .write ? [21] : job == .read ? [999] : []),
                             slots: frames.map(\.slots.count).max() ?? 1)
                    FlowLayout(spacing: 8) {
                        ForEach(frames[step].chips.indices, id: \.self) { i in
                            let chip = frames[step].chips[i]
                            ValueChip(name: chip.name, value: chip.value, tint: chip.tint)
                        }
                    }
                }
            }
            .id([AnyHashable(job), key, shape])
        }
    }

    // MARK: Read

    private var tree: ToyLSM {
        var tree = ToyLSM()
        if shape != .asIs { tree.flush() }
        if shape == .compacted { tree.compact() }
        if shape == .early { tree.compactTooEarly([2, 3]) }
        return tree
    }

    private var reading: [LsmFrame] {
        let tree = tree, visits = tree.read(key), name = ToyLSM.name(key)
        var frame = LsmFrame(slots: [.memtable(tree.memtable)] + tree.tables.map { .table($0) }, column: key, visited: 0)
        frame.note = lang.t("`SELECT lsm_get('\(name)')`. The search goes from the newest source to the oldest, and stops at the first version it finds.",
                            "`SELECT lsm_get('\(name)')`. A busca vai da fonte mais nova para a mais velha e para na primeira versão que achar.")
        frame.chips = readChips([], answer: "…")
        var frames = [frame]
        for (i, visit) in visits.enumerated() {
            let last = i == visits.count - 1
            frame.visited = i + 1
            frame.verdicts.append(verdict(visit))
            frame.note = note(visit, last: last, hidden: hiddenVersions(tree, visit))
            var answer = "…"
            switch visit {
            case .memtable(let entry?), .found(_, let entry): (answer, frame.lit) = (entry.value ?? "NULL", entry.seq)
            default: if last { answer = "NULL" }
            }
            frame.chips = readChips(visits.prefix(i + 1), answer: answer)
            frames.append(frame)
        }
        return frames
    }

    private func readChips(_ visits: ArraySlice<ToyLSM.Visit>, answer: String) -> [LsmFrame.Chip] {
        let skipped = visits.count { if case .memtable = $0 { false } else { !$0.opened } }
        return [
            .init(name: lang.t("SSTables opened", "SSTables abertas"), value: "\(visits.count(where: \.opened))"),
            .init(name: lang.t("skipped", "puladas"), value: "\(skipped)", tint: TokenPalette.type),
            .init(name: lang.t("answer", "resposta"), value: answer, tint: answer == "…" ? Theme.secondary : Theme.pass),
        ]
    }

    /// The older versions of the same key that the read never even got to see.
    private func hiddenVersions(_ tree: ToyLSM, _ visit: ToyLSM.Visit) -> [String] {
        let seq: Int
        switch visit {
        case .memtable(let entry?), .found(_, let entry): seq = entry.seq
        default: return []
        }
        return tree.tables.filter { $0.entries.contains { $0.key == key && $0.seq < seq } }.map { "`\($0.name)`" }
    }

    private func verdict(_ visit: ToyLSM.Visit) -> LsmFrame.Verdict {
        switch visit {
        case .memtable(nil): .init(text: lang.t("not here", "não tem"), tint: Theme.secondary)
        case .memtable(let entry?): .init(text: lang.t("found number \(entry.seq)", "achou a \(entry.seq)"), tint: Theme.pass)
        case .outOfRange: .init(text: lang.t("skipped: out of range", "pulada: fora da faixa"), tint: TokenPalette.type)
        case .bloom: .init(text: lang.t("skipped: the bloom says no", "pulada: o bloom diz não"), tint: TokenPalette.type)
        case .falsePositive: .init(text: lang.t("opened for nothing", "aberta à toa"), tint: Theme.warn)
        case .found(_, let entry): .init(text: lang.t("opened: number \(entry.seq)", "aberta: achou a \(entry.seq)"), tint: Theme.pass)
        }
    }

    private func note(_ visit: ToyLSM.Visit, last: Bool, hidden: [String]) -> String {
        let nothing = last ? lang.t(" There is nowhere else to look: the key doesn't exist.", " Não há mais onde procurar: a chave não existe.") : ""
        switch visit {
        case .memtable(nil): return lang.t("The memtable is in memory and costs nothing on disk. The key isn't in it.", "A memtable está na memória e não custa disco. A chave não está nela.")
        case .outOfRange(let table):
            let (low, high) = (ToyLSM.name(table.range.lowerBound), ToyLSM.name(table.range.upperBound))
            return lang.t("`\(table.name)` goes from `\(low)` to `\(high)`, and the key is outside. The file isn't even opened.",
                          "A `\(table.name)` vai de `\(low)` a `\(high)`, e a chave está fora. O arquivo nem é aberto.") + nothing
        case .bloom(let table):
            return lang.t("The key falls inside the range, but one of its three bits is off in the bloom filter: it certainly isn't in `\(table.name)`.",
                          "A chave cai dentro da faixa, mas um dos três bits dela está apagado no bloom filter: na `\(table.name)` ela não está, com certeza.") + nothing
        case .falsePositive(let table):
            return lang.t("The three bits are on, turned on by other keys. `\(table.name)` was opened and doesn't have it: a false positive.",
                          "Os três bits estão acesos, ligados por outras chaves. A `\(table.name)` foi aberta e não a tem: um falso positivo.") + nothing
        case .memtable(let entry?), .found(_, let entry):
            if entry.value == nil {
                return lang.t("It found a **tombstone**, and answers that the key doesn't exist. Without it, the search would go down and bring back `v1` from \(hidden.first ?? "").",
                              "Achou uma **lápide**, e responde que a chave não existe. Sem ela, a busca desceria e traria de volta o `v1` da \(hidden.first ?? "").")
            }
            if shape == .early, key == 2 {
                return lang.t("**The deleted key came back.** The tombstone was thrown away with an older version still below it, and there was nothing left to hide it.",
                              "**A chave apagada voltou.** A lápide foi jogada fora com uma versão mais velha ainda embaixo, e não sobrou nada que a escondesse.")
            }
            let found = lang.t("Found `\(entry.value ?? "")`, number \(entry.seq), and the search ends here.", "Achou `\(entry.value ?? "")`, a escrita número \(entry.seq), e a busca termina aqui.")
            return hidden.isEmpty ? found : found + lang.t(" The old version in \(hidden.joined(separator: ", ")) still exists, and nobody sees it.",
                                                           " A versão velha na \(hidden.joined(separator: ", ")) continua lá, e ninguém a vê.")
        }
    }

    // MARK: Write

    private var writing: [LsmFrame] {
        var tree = ToyLSM()
        var frames: [LsmFrame] = []
        func add(_ note: String, wal: [ToyLSM.Entry]? = nil, before: ToyLSM? = nil, lit: Int? = nil) {
            var frame = LsmFrame(slots: [.memtable((before ?? tree).memtable), .wal(wal ?? tree.wal)] + tree.tables.map { .table($0) })
            (frame.note, frame.lit, frame.chips) = (note, lit, score(before ?? tree))
            frames.append(frame)
        }
        add(lang.t("The WAL has four writes, and the memtable three keys: it is a map, and only keeps the last version of `user:020`.",
                   "O WAL tem quatro escritas, e a memtable, três chaves: ela é um mapa, e só guarda a última versão de `user:020`."))
        let before = tree
        tree.put(21, "v1")
        add(lang.t("`lsm_put('user:021', 'v1')`. First the WAL: one record at the end of the file. If the machine goes down now, the write comes back from here.",
                   "`lsm_put('user:021', 'v1')`. Primeiro o WAL: um registro no fim do arquivo. Se a máquina cair agora, é daqui que a escrita volta."), before: before, lit: 23)
        add(lang.t("Then the memtable, which keeps the keys in order. No SSTable was read or changed.", "Depois a memtable, que mantém as chaves em ordem. Nenhuma SSTable foi lida nem alterada."), lit: 23)
        tree.delete(13)
        add(lang.t("`lsm_del('user:013')`. Deleting is also writing: a tombstone. The `v1` in `sstable_2` stays where it was.",
                   "`lsm_del('user:013')`. Apagar também é gravar: entra uma lápide. O `v1` da `sstable_2` fica onde estava."), lit: 24)
        let wal = tree.wal
        tree.flush()
        add(lang.t("**Flush.** The whole memtable goes down at once, already in order, as a new SSTable. It is one sequential write.",
                   "**Flush.** A memtable inteira desce de uma vez, já em ordem, como uma SSTable nova. É uma escrita só, em sequência."), wal: wal)
        add(lang.t("Only with the SSTable on disk can the WAL go. The next write begins an empty memtable.", "Só com a SSTable no disco o WAL pode ir embora. A próxima escrita começa uma memtable vazia."))
        return frames
    }

    private func score(_ tree: ToyLSM, copied: Int = 0) -> [LsmFrame.Chip] {
        [
            .init(name: lang.t("user writes", "escritas do usuário"), value: "\(tree.userWrites)"),
            .init(name: lang.t("rows written to SSTables", "linhas gravadas em SSTable"), value: "\(tree.tableWrites + copied)"),
            .init(name: lang.t("versions stored", "versões guardadas"), value: "\(tree.versions + copied)"),
            .init(name: lang.t("live keys", "chaves vivas"), value: "\(tree.alive)", tint: Theme.pass),
        ]
    }

    // MARK: Compact

    private var compacting: [LsmFrame] {
        var tree = ToyLSM()
        tree.flush()
        let old = tree
        tree.compact()
        let result = tree.tables[0], keys = ToyLSM.newest(old.tables).map(\.key)
        func versions(_ key: Int) -> [(table: ToyLSM.Table, entry: ToyLSM.Entry)] {
            old.tables.compactMap { table in table.entries.first { $0.key == key }.map { (table, $0) } }.sorted { $0.entry.seq > $1.entry.seq }
        }
        // Consecutive keys that have only one version, in the same SSTable, go by in a single step.
        var runs: [[Int]] = []
        for key in keys {
            let mine = versions(key)
            if mine.count == 1, let last = runs.last?.last, case let before = versions(last), before.count == 1, before[0].table == mine[0].table {
                runs[runs.count - 1].append(key)
            } else {
                runs.append([key])
            }
        }
        var frame = LsmFrame(slots: old.tables.map { .table($0) } + [.result(result.id, [])])
        frame.note = lang.t("The three SSTables are in key order, so one pass is enough: a cursor on each, always taking the smallest key.",
                            "As três SSTables estão em ordem de chave, e basta uma passada: um cursor em cada uma, sempre na menor chave.")
        frame.chips = score(old)
        var frames = [frame], copied: [ToyLSM.Entry] = []
        for run in runs {
            let mine = versions(run[0]), winner = mine[0], name = "`\(ToyLSM.name(run[0]))`"
            copied += run.compactMap { key in result.entries.first { $0.key == key } }
            frame.slots[frame.slots.count - 1] = .result(result.id, copied)
            (frame.cursor, frame.column) = (run.last, nil)
            frame.sweep = run
            frame.chips = score(old, copied: copied.count)
            frame.note = if winner.entry.value == nil {
                lang.t("\(name): the newest is the tombstone, number \(winner.entry.seq). Nothing older is left below, so tombstone and old version both go.",
                       "\(name): a mais nova é a lápide, número \(winner.entry.seq). Não sobra nada mais velho embaixo, e saem a lápide e a versão velha.")
            } else if mine.count > 1 {
                lang.t("\(name) is in two of them. The higher number wins: \(winner.entry.seq), from `\(winner.table.name)`. Number \(mine[1].entry.seq) isn't copied.",
                       "\(name) está em duas. Vale o número maior: \(winner.entry.seq), da `\(winner.table.name)`. A \(mine[1].entry.seq) não é copiada.")
            } else if run.count == 1 {
                lang.t("\(name) has one version only, in `\(winner.table.name)`. Even so it is written again: that is the price of compacting.",
                       "\(name) só tem uma versão, na `\(winner.table.name)`. Mesmo assim é gravada de novo: esse é o preço de compactar.")
            } else {
                lang.t("From \(name) to `\(ToyLSM.name(run.last!))`, one version of each, all copied as they are.", "De \(name) a `\(ToyLSM.name(run.last!))`, uma versão de cada, todas copiadas como estão.")
            }
            frames.append(frame)
        }
        frame.slots = old.tables.map { .deleted($0) } + [.table(result)]
        (frame.cursor, frame.sweep, frame.chips) = (nil, [], score(tree))
        frame.note = lang.t("With the new SSTable on disk, the three old ones are deleted. **\(old.versions) rows became \(result.entries.count)**, and a read now has a single file to look at.",
                            "Com a SSTable nova no disco, as três velhas são apagadas. **\(old.versions) linhas viraram \(result.entries.count)**, e uma leitura agora só tem um arquivo para olhar.")
        return frames + [frame]
    }
}

/// What the scene shows in one step.
struct LsmFrame {
    enum Slot {
        case memtable([ToyLSM.Entry])
        case wal([ToyLSM.Entry])
        case table(ToyLSM.Table)
        /// The SSTable compaction is writing.
        case result(Int, [ToyLSM.Entry])
        case deleted(ToyLSM.Table)
    }
    struct Verdict { let text: String, tint: Color }
    struct Chip { let name: String, value: String; var tint = TokenPalette.identifier }

    var slots: [Slot]
    /// The column of the searched key, and how many sources the search has already looked at.
    var column: Int?
    var visited: Int?
    var verdicts: [Verdict] = []
    /// The highlighted write, by number.
    var lit: Int?
    /// The keys of this compaction step and the last one already handled.
    var sweep: [Int] = []
    var cursor: Int?
    var note = ""
    var chips: [Chip] = []
}

private struct LsmStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var width: CGFloat = 560
    let frame: LsmFrame
    let keys: [Int]
    let slots: Int

    private var k: CGFloat { scale.figureScale }
    private var head: CGFloat { 18 * k }
    private var title: CGFloat { 17 * k }
    private var cell: CGFloat { 32 * k }
    private var pitch: CGFloat { title + cell + 9 * k }
    private var column: CGFloat { width / CGFloat(keys.count) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            sweep
            ForEach(keys, id: \.self) { key in
                Text(verbatim: "\(key)")
                    .font(.system(size: max(10 * k, Theme.minimumSize), weight: active(key) ? .bold : .regular, design: .monospaced))
                    .foregroundStyle(active(key) ? TokenPalette.keyword : Theme.secondary)
                    .lineLimit(1).minimumScaleFactor(0.8)
                    .framed(CGRect(x: x(key), y: 0, width: column, height: head))
            }
            ForEach(Array(frame.slots.enumerated()), id: \.element.id) { i, slot in
                row(slot, i)
                    .opacity(dimmed(i) ? 0.42 : 1)
                    .transition(.opacity)
            }
            ForEach(cells, id: \.id) { item in
                LsmCell(entry: item.entry, look: item.look)
                    .opacity(dimmed(item.slot) ? 0.42 : 1)
                    .framed(item.rect)
                    .transition(.opacity.combined(with: .scale(scale: 0.6)))
            }
        }
        .frame(maxWidth: 720)
        .frame(height: head + CGFloat(slots) * pitch)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("The LSM-tree, one key per column", "A LSM-tree, uma chave por coluna"))
        .accessibilityValue(spoken)
    }

    // MARK: Places

    private func x(_ key: Int) -> CGFloat { CGFloat(keys.firstIndex(of: key) ?? 0) * column }
    private func y(_ slot: Int) -> CGFloat { head + CGFloat(slot) * pitch }
    private func active(_ key: Int) -> Bool { frame.column == key || frame.sweep.contains(key) }
    private func dimmed(_ slot: Int) -> Bool { frame.visited.map { slot >= max($0, 1) } ?? false }

    private struct Item { let id: String, entry: ToyLSM.Entry, look: SceneCell.Look, rect: CGRect, slot: Int }

    /// All versions in view. The id is the write's number: on flush, the cell goes down from memory to disk.
    private var cells: [Item] {
        frame.slots.enumerated().flatMap { i, slot -> [Item] in
            let top = y(i) + title
            @MainActor func column(_ prefix: String, _ entries: [ToyLSM.Entry]) -> [Item] {
                entries.map { entry in
                    let spent = prefix == "v" && frame.cursor.map { entry.key <= $0 && !frame.sweep.contains(entry.key) } == true
                    let lit = frame.lit == entry.seq || (frame.sweep.contains(entry.key) && (prefix == "r" || newest(entry)))
                    return Item(id: "\(prefix)\(entry.seq)", entry: entry, look: lit ? .lit : spent ? .ghost : .plain,
                                rect: CGRect(x: x(entry.key) + 1, y: top + 2, width: self.column - 2, height: cell - 4), slot: i)
                }
            }
            switch slot {
            case .memtable(let entries): return column("v", entries)
            case .table(let table): return column(table.level == 1 ? "r" : "v", table.entries)
            case .result(_, let entries): return column("r", entries)
            case .wal, .deleted: return []
            }
        }
    }

    private func newest(_ entry: ToyLSM.Entry) -> Bool {
        !frame.slots.contains { if case .table(let table) = $0 { table.entries.contains { $0.key == entry.key && $0.seq > entry.seq } } else { false } }
    }

    /// The search's column, which goes down source by source, or the compaction's, from top to bottom.
    @ViewBuilder private var sweep: some View {
        if let first = frame.column ?? frame.sweep.first, let last = frame.column ?? frame.sweep.last {
            let bottom = frame.visited == 0 ? head : y(frame.visited ?? frame.slots.count) - 5 * k
            let rect = CGRect(x: x(first), y: 0, width: x(last) - x(first) + column, height: bottom)
            let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
            shape.fill(TokenPalette.keyword.opacity(0.13)).overlay(shape.strokeBorder(TokenPalette.keyword.opacity(0.6), lineWidth: 1)).framed(rect)
        }
    }

    // MARK: As fontes

    private func row(_ slot: LsmFrame.Slot, _ i: Int) -> some View {
        ZStack(alignment: .topLeading) {
            HStack(spacing: 6) {
                Text(verbatim: slot.name(lang)).fontWeight(.semibold).foregroundStyle(slot.tint)
                Text(verbatim: slot.place(lang)).foregroundStyle(Theme.secondary)
                Spacer(minLength: 4)
                if frame.verdicts.indices.contains(i) {
                    Text(verbatim: frame.verdicts[i].text).fontWeight(.semibold).foregroundStyle(frame.verdicts[i].tint)
                }
            }
            .font(.system(size: max(11 * k, Theme.minimumSize)))
            .lineLimit(1)
            .framed(CGRect(x: 0, y: y(i), width: width, height: title))
            strip(slot).framed(stripRect(slot, i))
            if case .wal(let entries) = slot { log(entries, i) }
        }
    }

    private func strip(_ slot: LsmFrame.Slot) -> some View {
        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous), gone = slot.isDeleted
        return shape.fill(slot.tint.opacity(gone ? 0 : 0.07))
            .overlay(shape.strokeBorder(slot.tint.opacity(gone ? 0.25 : 0.4), style: StrokeStyle(lineWidth: 1, dash: slot.isTable ? [] : [3, 3])))
    }

    /// An SSTable takes up its band, from the smallest to the largest key; the rest is a whole row.
    private func stripRect(_ slot: LsmFrame.Slot, _ i: Int) -> CGRect {
        let row = CGRect(x: 0, y: y(i) + title, width: width, height: cell)
        guard let range = slot.range else { return row }
        return CGRect(x: x(range.lowerBound), y: row.minY, width: x(range.upperBound) - x(range.lowerBound) + column, height: cell)
    }

    private func log(_ entries: [ToyLSM.Entry], _ i: Int) -> some View {
        ForEach(Array(entries.enumerated()), id: \.element.seq) { n, entry in
            let name = String(ToyLSM.name(entry.key).suffix(3))
            SceneCell(text: "\(entry.seq) \(entry.value == nil ? "✗" : "")\(name)", tint: entry.value == nil ? Theme.warn : TokenPalette.type, look: frame.lit == entry.seq ? .lit : .plain)
                .framed(CGRect(x: 4 + CGFloat(n) * (width - 8) / 6, y: y(i) + title + 5 * k, width: (width - 8) / 6 - 4, height: cell - 10 * k))
                .transition(.opacity)
        }
    }

    private var spoken: String {
        frame.slots.enumerated().map { i, slot in
            let verdict = frame.verdicts.indices.contains(i) ? ", " + frame.verdicts[i].text : ""
            return "\(slot.name(lang)): \(lang.many(slot.count, "row", "rows", "linha", "linhas"))\(verdict)"
        }.joined(separator: ". ")
    }
}

private extension LsmFrame.Slot {
    var id: String {
        switch self {
        case .memtable: "memtable"
        case .wal: "wal"
        case .table(let table), .deleted(let table): "sst\(table.id)"
        case .result(let id, _): "sst\(id)"
        }
    }

    func name(_ lang: AppLanguage) -> String {
        switch self {
        case .memtable: "memtable"
        case .wal: "WAL"
        case .table(let table), .deleted(let table): table.name
        case .result(let id, _): "sstable_\(id)"
        }
    }

    func place(_ lang: AppLanguage) -> String {
        switch self {
        case .memtable: lang.t("in memory", "na memória")
        case .wal: lang.t("on disk, in writing order", "no disco, na ordem das escritas")
        case .table(let table): lang.t("L\(table.level), on disk", "L\(table.level), no disco")
        case .result: lang.t("L1, being written", "L1, sendo gravada")
        case .deleted: lang.t("deleted", "apagada")
        }
    }

    var tint: Color {
        switch self {
        case .memtable, .wal: TokenPalette.type
        case .table, .result: TokenPalette.identifier
        case .deleted: Theme.tertiary
        }
    }

    var range: ClosedRange<Int>? {
        switch self {
        case .table(let table), .deleted(let table): table.range
        case .result(_, let entries): entries.first.map { $0.key ... entries.last!.key }
        case .memtable, .wal: nil
        }
    }

    var isTable: Bool { if case .table = self { true } else { false } }
    var isDeleted: Bool { if case .deleted = self { true } else { false } }

    var count: Int {
        switch self {
        case .memtable(let entries), .wal(let entries), .result(_, let entries): entries.count
        case .table(let table): table.entries.count
        case .deleted: 0
        }
    }
}

/// A version: the value and, below, the write's number. The tombstone is a cross.
private struct LsmCell: View {
    @Environment(\.textScale) private var scale
    let entry: ToyLSM.Entry
    let look: SceneCell.Look

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 4, style: .continuous), tint = entry.value == nil ? Theme.warn : TokenPalette.identifier, k = scale.figureScale
        VStack(spacing: 0) {
            Text(verbatim: entry.value ?? "✗").font(.system(size: max(11 * k, Theme.minimumSize), weight: .bold, design: .monospaced))
                .foregroundStyle(look == .ghost ? Theme.tertiary : entry.value == nil ? Theme.warn : Theme.text)
            Text(verbatim: "\(entry.seq)").font(.system(size: max(10 * k, Theme.minimumSize), design: .monospaced))
                .foregroundStyle(look == .ghost ? Theme.tertiary : Theme.secondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(tint.opacity(look == .lit ? 0.38 : look == .ghost ? 0 : 0.14), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(look == .lit ? 1 : look == .ghost ? 0.25 : 0.45), lineWidth: look == .lit ? 1.5 : 1))
    }
}
