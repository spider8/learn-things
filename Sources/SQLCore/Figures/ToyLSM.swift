/// A LSM-tree de brinquedo do capítulo 23, com as mesmas regras das funções `lsm_*` do setup.
package struct ToyLSM: Hashable, Sendable {
    /// Uma versão de uma chave; sem valor, é a lápide de quem foi apagado.
    package struct Entry: Hashable, Sendable {
        package let key: Int
        package let value: String?
        package let seq: Int
    }

    package struct Table: Hashable, Sendable, Identifiable {
        package let id: Int
        package let level: Int
        package let entries: [Entry]
        package var name: String { "sstable_\(id)" }
        package var range: ClosedRange<Int> { entries.first!.key ... entries.last!.key }
        /// O bloom de 64 bits do setup: três posições por chave, tiradas de um hash só.
        package var bloom: UInt64 { entries.reduce(0) { bits, entry in ToyLSM.bits(entry.key).reduce(bits) { $0 | 1 << UInt64($1) } } }
        package func mayHave(_ key: Int) -> Bool { ToyLSM.bits(key).allSatisfy { bloom >> UInt64($0) & 1 == 1 } }
    }

    package private(set) var memtable: [Entry] = []
    package private(set) var wal: [Entry] = []
    /// Na ordem em que uma leitura as consulta: nível a nível, da mais nova para a mais velha.
    package private(set) var tables: [Table] = []
    package private(set) var userWrites = 0
    package private(set) var tableWrites = 0
    private var next = 1

    /// O estado em que o setup do capítulo deixa a árvore.
    package init() {
        for key in 1...12 { put(key, "v1") }
        flush()
        put(5, "v2")
        for key in 13...16 { put(key, "v1") }
        delete(2)
        flush()
        put(3, "v3")
        put(20, "v1")
        delete(7)
        put(20, "v2")
    }

    package static func name(_ key: Int) -> String { "user:" + String(repeating: "0", count: max(0, 3 - "\(key)".count)) + "\(key)" }

    package static func bits(_ key: Int) -> [Int] {
        let hash = PostgresHash.text(name(key))
        return [0, 6, 12].map { Int(hash >> Int32($0) & 63) }
    }

    // MARK: Escrever

    package mutating func put(_ key: Int, _ value: String) { write(key, value) }
    package mutating func delete(_ key: Int) { write(key, nil) }

    private mutating func write(_ key: Int, _ value: String?) {
        userWrites += 1
        let entry = Entry(key: key, value: value, seq: userWrites)
        wal.append(entry)
        memtable.removeAll { $0.key == key }
        memtable.append(entry)
        memtable.sort { $0.key < $1.key }
    }

    package mutating func flush() {
        guard !memtable.isEmpty else { return }
        add(memtable, level: 0)
        (memtable, wal) = ([], [])
    }

    /// Junta tudo em L1. Não há nada mais velho embaixo, e as lápides podem sumir.
    package mutating func compact() { merge(Set(tables.map(\.id)), level: 1) }

    /// O erro de propósito: junta só as SSTables dadas e joga as lápides fora, com uma mais velha ainda embaixo.
    package mutating func compactTooEarly(_ ids: Set<Int>) { merge(ids, level: 0) }

    private mutating func merge(_ ids: Set<Int>, level: Int) {
        let kept = Self.newest(tables.filter { ids.contains($0.id) }).filter { $0.value != nil }
        tables.removeAll { ids.contains($0.id) }
        add(kept, level: level)
    }

    private mutating func add(_ entries: [Entry], level: Int) {
        tables.append(Table(id: next, level: level, entries: entries))
        tables.sort { ($0.level, -$0.id) < ($1.level, -$1.id) }
        next += 1
        tableWrites += entries.count
    }

    /// A versão mais nova de cada chave, em ordem de chave, com as lápides.
    package static func newest(_ tables: [Table]) -> [Entry] {
        Dictionary(grouping: tables.flatMap(\.entries), by: \.key).values.map { $0.max { $0.seq < $1.seq }! }.sorted { $0.key < $1.key }
    }

    // MARK: Ler

    package enum Visit: Hashable, Sendable {
        case memtable(Entry?)
        case outOfRange(Table)
        case bloom(Table)
        /// O bloom disse "talvez", e a SSTable foi aberta à toa.
        case falsePositive(Table)
        case found(Table, Entry)

        package var opened: Bool {
            switch self {
            case .falsePositive, .found: true
            default: false
            }
        }
    }

    /// O caminho de uma leitura. A primeira versão encontrada encerra a busca.
    package func read(_ key: Int) -> [Visit] {
        let inMemory = memtable.first { $0.key == key }
        var visits = [Visit.memtable(inMemory)]
        if inMemory != nil { return visits }
        for table in tables {
            if !table.range.contains(key) { visits.append(.outOfRange(table)); continue }
            if !table.mayHave(key) { visits.append(.bloom(table)); continue }
            guard let entry = table.entries.first(where: { $0.key == key }) else { visits.append(.falsePositive(table)); continue }
            visits.append(.found(table, entry))
            return visits
        }
        return visits
    }

    // MARK: O placar

    package var versions: Int { memtable.count + tables.reduce(0) { $0 + $1.entries.count } }
    package var alive: Int {
        Dictionary(grouping: memtable + tables.flatMap(\.entries), by: \.key).values.count { $0.max { $0.seq < $1.seq }!.value != nil }
    }
}
