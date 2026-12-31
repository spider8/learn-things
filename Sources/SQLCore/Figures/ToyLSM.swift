/// The toy LSM-tree of chapter 23, with the same rules as the `lsm_*` functions of the setup.
package struct ToyLSM: Hashable, Sendable {
    /// A version of a key; with no value, it is the tombstone of a deleted one.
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
        /// The setup's 64-bit bloom: three positions per key, taken from a single hash.
        package var bloom: UInt64 { entries.reduce(0) { bits, entry in ToyLSM.bits(entry.key).reduce(bits) { $0 | 1 << UInt64($1) } } }
        package func mayHave(_ key: Int) -> Bool { ToyLSM.bits(key).allSatisfy { bloom >> UInt64($0) & 1 == 1 } }
    }

    package private(set) var memtable: [Entry] = []
    package private(set) var wal: [Entry] = []
    /// In the order a read consults them: level by level, from newest to oldest.
    package private(set) var tables: [Table] = []
    package private(set) var userWrites = 0
    package private(set) var tableWrites = 0
    private var next = 1

    /// The state the chapter's setup leaves the tree in.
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

    // MARK: Write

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

    /// Merges everything into L1. There is nothing older below, and the tombstones can disappear.
    package mutating func compact() { merge(Set(tables.map(\.id)), level: 1) }

    /// The mistake on purpose: merges only the given SSTables and throws away the tombstones, with
    /// an older one still below.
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

    /// The newest version of each key, in key order, with the tombstones.
    package static func newest(_ tables: [Table]) -> [Entry] {
        Dictionary(grouping: tables.flatMap(\.entries), by: \.key).values.map { $0.max { $0.seq < $1.seq }! }.sorted { $0.key < $1.key }
    }

    // MARK: Read

    package enum Visit: Hashable, Sendable {
        case memtable(Entry?)
        case outOfRange(Table)
        case bloom(Table)
        /// The bloom said "maybe", and the SSTable was opened for nothing.
        case falsePositive(Table)
        case found(Table, Entry)

        package var opened: Bool {
            switch self {
            case .falsePositive, .found: true
            default: false
            }
        }
    }

    /// The path of a read. The first version found ends the search.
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

    // MARK: The scoreboard

    package var versions: Int { memtable.count + tables.reduce(0) { $0 + $1.entries.count } }
    package var alive: Int {
        Dictionary(grouping: memtable + tables.flatMap(\.entries), by: \.key).values.count { $0.max { $0.seq < $1.seq }!.value != nil }
    }
}
