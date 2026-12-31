/// A transaction with savepoints: who wrote each row and what `ROLLBACK TO` marks as aborted.
public struct SavepointStack: Sendable, Equatable {
    public struct Row: Sendable, Equatable, Identifiable {
        public let id: Int
        public let name: String
        /// The xid of the transaction or subtransaction that wrote it.
        public let xmin: Int
        public internal(set) var aborted = false
    }

    /// A level of the stack. The first is the transaction.
    public struct Level: Sendable, Equatable {
        /// `nil` for the transaction.
        public let savepoint: String?
        /// Assigned on the first write within the level.
        public internal(set) var xid: Int?
    }

    public private(set) var levels = [Level(savepoint: nil)]
    public private(set) var rows: [Row] = []
    public private(set) var log: [String] = []
    private var next: Int

    public init(firstXid: Int = 2_249) { next = firstXid }

    public var savepoints: [String] { levels.compactMap(\.savepoint) }

    /// A subtransaction never has an xid before the outer one.
    public mutating func insert(_ name: String) {
        for i in levels.indices where levels[i].xid == nil {
            levels[i].xid = next
            next += 1
        }
        rows.append(Row(id: rows.count + 1, name: name, xmin: levels[levels.count - 1].xid!))
        log.append("INSERT INTO people VALUES (\(rows.count), '\(name)', NULL)")
    }

    public mutating func savepoint(_ name: String) {
        levels.append(Level(savepoint: name))
        log.append("SAVEPOINT \(name)")
    }

    /// Aborts the savepoint's level and those above. It stays on the stack, with a new level and
    /// still no xid.
    public mutating func rollback(to name: String) {
        guard let at = levels.lastIndex(where: { $0.savepoint == name }) else { return }
        let gone = Set(levels[at...].compactMap(\.xid)).union(released.filter { $0.under >= at }.map(\.xid))
        for i in rows.indices where gone.contains(rows[i].xmin) { rows[i].aborted = true }
        released.removeAll { $0.under >= at }
        levels.removeSubrange(at...)
        levels.append(Level(savepoint: name))
        log.append("ROLLBACK TO \(name)")
    }

    /// Discards the mark: the rows now depend on the level below.
    public mutating func release(_ name: String) {
        guard let at = levels.lastIndex(where: { $0.savepoint == name }) else { return }
        for i in released.indices where released[i].under >= at { released[i].under = at - 1 }
        released += levels[at...].compactMap(\.xid).map { (Released(xid: $0, under: at - 1)) }
        levels.removeSubrange(at...)
        log.append("RELEASE \(name)")
    }

    private struct Released: Sendable, Equatable {
        let xid: Int
        var under: Int
    }

    private var released: [Released] = []
}
