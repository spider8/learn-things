/// `SELECT id, 100 / stock FROM products LIMIT n`, row by row, with and without a `Sort` in
/// between. The division is computed in the `Seq Scan`, the lowest node that has the columns.
public struct PullStory: Equatable, Sendable {
    /// `stock` of the first eight rows of `products`, in physical order, which here is that of `id`.
    public static let stock = [12, 20, 5, 150, 60, 25, 0, 80]
    public static let table = 34

    public enum Node: Int, CaseIterable, Sendable { case limit, sort, scan }

    public enum Phase: Equatable, Sendable { case start, row(Int), satisfied, failed(Int) }

    public struct Moment: Equatable, Sendable {
        public let phase: Phase
        /// The nodes that received a request at this step, and how many each one has received so far.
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
            // With the `Sort`, the first request from `Limit` hasn't returned yet: only `Sort` asks again.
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
