/// Uma transação com savepoints: quem escreveu cada linha e o que `ROLLBACK TO` marca como abortado.
public struct SavepointStack: Sendable, Equatable {
    public struct Row: Sendable, Equatable, Identifiable {
        public let id: Int
        public let name: String
        /// O xid da transação ou da subtransação que a escreveu.
        public let xmin: Int
        public internal(set) var aborted = false
    }

    /// Um nível da pilha. O primeiro é a transação.
    public struct Level: Sendable, Equatable {
        /// `nil` na transação.
        public let savepoint: String?
        /// Sai na primeira escrita dentro do nível.
        public internal(set) var xid: Int?
    }

    public private(set) var levels = [Level(savepoint: nil)]
    public private(set) var rows: [Row] = []
    public private(set) var log: [String] = []
    private var next: Int

    public init(firstXid: Int = 2_249) { next = firstXid }

    public var savepoints: [String] { levels.compactMap(\.savepoint) }

    /// Uma subtransação nunca tem xid antes da de fora.
    public mutating func insert(_ name: String) {
        for i in levels.indices where levels[i].xid == nil {
            levels[i].xid = next
            next += 1
        }
        rows.append(Row(id: rows.count + 1, name: name, xmin: levels[levels.count - 1].xid!))
        log.append("INSERT INTO pessoas VALUES (\(rows.count), '\(name)', NULL)")
    }

    public mutating func savepoint(_ name: String) {
        levels.append(Level(savepoint: name))
        log.append("SAVEPOINT \(name)")
    }

    /// Aborta o nível do savepoint e os de cima. Ele continua na pilha, com um nível novo e ainda sem xid.
    public mutating func rollback(to name: String) {
        guard let at = levels.lastIndex(where: { $0.savepoint == name }) else { return }
        let gone = Set(levels[at...].compactMap(\.xid)).union(released.filter { $0.under >= at }.map(\.xid))
        for i in rows.indices where gone.contains(rows[i].xmin) { rows[i].aborted = true }
        released.removeAll { $0.under >= at }
        levels.removeSubrange(at...)
        levels.append(Level(savepoint: name))
        log.append("ROLLBACK TO \(name)")
    }

    /// Descarta a marca: as linhas passam a depender do nível de baixo.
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
