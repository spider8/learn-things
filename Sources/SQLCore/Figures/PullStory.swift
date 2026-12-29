/// `SELECT id, 100 / estoque FROM produtos LIMIT n`, linha a linha, com e sem um `Sort` no meio.
/// A divisão é calculada no `Seq Scan`, o nó mais baixo que tem as colunas.
public struct PullStory: Equatable, Sendable {
    /// `estoque` das oito primeiras linhas de `produtos`, na ordem física, que aqui é a do `id`.
    public static let stock = [12, 20, 5, 150, 60, 25, 0, 80]
    public static let table = 34

    public enum Node: Int, CaseIterable, Sendable { case limit, sort, scan }

    public enum Phase: Equatable, Sendable { case start, row(Int), satisfied, failed(Int) }

    public struct Moment: Equatable, Sendable {
        public let phase: Phase
        /// Os nós que receberam um pedido neste passo, e quantos cada um já recebeu.
        public let asked: Set<Node>, calls: [Node: Int]
        public let read: Int, held: Int, sent: Int
    }

    public let sorted: Bool, limit: Int

    public init(sorted: Bool, limit: Int) {
        self.sorted = sorted
        self.limit = min(max(limit, 1), Self.stock.count)
    }

    public var nodes: [Node] { sorted ? Node.allCases : [.limit, .scan] }

    public var moments: [Moment] {
        var found = [Moment(phase: .start, asked: [], calls: [:], read: 0, held: 0, sent: 0)]
        let wanted = sorted ? Self.stock.count : limit
        for row in 1...wanted {
            let broken = Self.stock[row - 1] == 0, delivered = broken ? row - 1 : row
            // Com o `Sort`, o primeiro pedido do `Limit` ainda não voltou: quem pede de novo é só o `Sort`.
            let asked: Set<Node> = !sorted ? [.limit, .scan] : row == 1 ? [.limit, .sort, .scan] : [.scan]
            found.append(Moment(phase: broken ? .failed(row) : .row(row), asked: asked,
                                calls: [.limit: sorted ? 1 : row, .sort: sorted ? 1 : 0, .scan: row],
                                read: row, held: sorted ? delivered : 0, sent: sorted ? 0 : delivered))
            if broken { return found }
        }
        found.append(Moment(phase: .satisfied, asked: [.limit], calls: [.limit: limit + 1, .scan: limit], read: limit, held: 0, sent: limit))
        return found
    }

    public var fails: Bool { if case .failed = moments.last!.phase { true } else { false } }
}
