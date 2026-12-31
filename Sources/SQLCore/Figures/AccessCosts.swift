/// O custo, para o planner, de cada caminho até uma fração de `events` (capítulo 14): `WHERE column_name BETWEEN 1 AND n`.
/// Medido com um caminho ligado de cada vez; `AccessFigureTests` mede de novo.
public struct AccessCosts: Sendable {
    public enum Column: String, CaseIterable, Sendable {
        /// A chave primária, na ordem do arquivo.
        case id
        /// Espalhada pela tabela inteira, com um índice só dela.
        case user = "user_id"

        public var distinct: Int { self == .id ? EventosTable.rows : EventosTable.users }
    }

    public enum Path: String, CaseIterable, Sendable { case seqScan = "Seq Scan", indexScan = "Index Scan", bitmap = "Bitmap Heap Scan" }

    public struct Point: Sendable {
        /// Em porcentagem da tabela.
        public let share, index, bitmap: Double
        init(_ share: Double, _ index: Double, _ bitmap: Double) { (self.share, self.index, self.bitmap) = (share, index, bitmap) }
    }

    /// 1.525 páginas, 200.000 linhas e duas comparações em cada uma.
    public static let seqScan = 4525.0
    public let points: [Point]

    public init(_ column: Column, ssd: Bool) {
        points = switch (column, ssd) {
        case (.id, false): Self.table([(0.1, 13, 529), (0.5, 42, 1420), (1, 79, 1675), (1.5, 114, 1657), (2, 152, 1665), (3, 229, 1736), (5, 381, 1880), (10, 767, 2242), (20, 1545, 2972), (30, 2325, 3704), (40, 3102, 4433), (50, 3883, 5166), (60, 4660, 5895), (70, 5439, 6627), (80, 6183, 7325), (90, 6945, 8040), (100, 7732, 8779)])
        case (.user, false): Self.table([(0.1, 801, 588), (0.5, 3173, 1486), (1, 5051, 1671), (1.5, 6179, 1621), (2, 6204, 1651), (3, 6257, 1714), (5, 6351, 1829), (10, 6604, 2135), (20, 7089, 2724), (30, 7575, 3313), (40, 8071, 3916), (50, 8575, 4526), (60, 9069, 5126), (70, 9560, 5722), (80, 10057, 6324), (90, 10544, 6915), (100, 11028, 7503)])
        case (.id, true): Self.table([(0.1, 7, 192), (0.5, 30, 758), (1, 59, 1219), (1.5, 87, 1545), (2, 117, 1633), (3, 179, 1690), (5, 300, 1801), (10, 604, 2082), (20, 1223, 2653), (30, 1841, 3223), (40, 2458, 3792), (50, 3077, 4363), (60, 3694, 4932), (70, 4311, 5502), (80, 4901, 6046), (90, 5507, 6605), (100, 6132, 7182)])
        case (.user, true): Self.table([(0.1, 223, 217), (0.5, 888, 837), (1, 1420, 1318), (1.5, 1745, 1609), (2, 1767, 1637), (3, 1811, 1691), (5, 1893, 1794), (10, 2111, 2066), (20, 2530, 2588), (30, 2949, 3110), (40, 3379, 3646), (50, 3813, 4187), (60, 4241, 4720), (70, 4664, 5249), (80, 5092, 5782), (90, 5513, 6306), (100, 5933, 6831)])
        }
    }

    private static func table(_ rows: [(Double, Double, Double)]) -> [Point] { rows.map { Point($0.0, $0.1, $0.2) } }

    public func cost(_ path: Path, share: Double) -> Double {
        let next = min(max(points.firstIndex { $0.share >= share } ?? points.count - 1, 1), points.count - 1)
        let a = points[next - 1], b = points[next], t = (share - a.share) / (b.share - a.share)
        return switch path {
        case .seqScan: Self.seqScan
        case .indexScan: a.index + (b.index - a.index) * t
        case .bitmap: a.bitmap + (b.bitmap - a.bitmap) * t
        }
    }

    public func choice(share: Double) -> Path { Path.allCases.min { cost($0, share: share) < cost($1, share: share) }! }

    /// A porcentagem a partir da qual ler tudo é mais barato.
    public var crossing: Double {
        var low = points[0].share, high = 100.0
        while high - low > 0.05 {
            let middle = (low + high) / 2
            if choice(share: middle) == .seqScan { high = middle } else { low = middle }
        }
        return high
    }

    /// Quantas páginas da tabela têm alguma das linhas pedidas.
    public static func pages(_ column: Column, share: Double) -> Int {
        let table = EventosTable.shared, last = Int((share / 100 * Double(column.distinct)).rounded())
        guard column == .user else { return last < 1 ? 0 : table.page(last) + 1 }
        var seen = Set<Int>()
        for id in 1...EventosTable.rows where EventosTable.user(id) <= last {
            seen.insert(table.page(id))
            if seen.count == table.pageCount { break }
        }
        return seen.count
    }
}
