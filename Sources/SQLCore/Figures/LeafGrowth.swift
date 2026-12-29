/// As folhas de uma B-tree conforme as chaves chegam, em ordem ou ao acaso (capítulo 12). Uma simulação com as
/// capacidades das páginas de 8 kB; `ModelingFigureTests` a compara com os índices de verdade.
public struct LeafGrowth: Sendable {
    public enum Key: String, CaseIterable, Sendable {
        case bigint, v4 = "uuid v4", v7 = "uuid v7"

        /// Quantas chaves cabem numa folha, e quantas ficam na que se divide no fim do índice (`fillfactor` 90).
        var capacity: (full: Int, packed: Int) { self == .bigint ? (406, 366) : (290, 261) }
    }

    public struct Moment: Sendable {
        public let rows: Int
        /// O quanto cada folha está cheia, da esquerda para a direita.
        public let fill: [Double]
        /// As folhas em que caíram as últimas 100 chaves.
        public let touched: Set<Int>
        public var average: Double { fill.reduce(0, +) / Double(fill.count) }
    }

    public static let step = 2_500
    public static let last = 50_000
    public let key: Key
    /// Um a cada 2.500 inserções.
    public let moments: [Moment]

    public init(_ key: Key) {
        self.key = key
        let (full, packed) = key.capacity
        var leaves: [[UInt64]] = [[]], moments: [Moment] = [], recent: [UInt64] = []
        var state: UInt64 = 42
        func random() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
        func place(_ value: UInt64) -> Int {
            var low = 0, high = leaves.count - 1
            while low < high {
                let middle = (low + high + 1) / 2
                if leaves[middle].first.map({ $0 <= value }) ?? true { low = middle } else { high = middle - 1 }
            }
            return low
        }
        for row in 1...Self.last {
            let value = key == .v4 ? random() : UInt64(row)
            let leaf = place(value)
            let at = leaves[leaf].firstIndex { $0 > value } ?? leaves[leaf].count
            leaves[leaf].insert(value, at: at)
            if leaves[leaf].count > full {
                let rightmost = leaf == leaves.count - 1
                let cut = rightmost ? packed : leaves[leaf].count / 2
                leaves.insert(Array(leaves[leaf][cut...]), at: leaf + 1)
                leaves[leaf].removeLast(leaves[leaf].count - cut)
            }
            recent.append(value)
            if recent.count > 100 { recent.removeFirst() }
            if row.isMultiple(of: Self.step) {
                moments.append(Moment(rows: row, fill: leaves.map { Double($0.count) / Double(full) }, touched: Set(recent.map(place))))
            }
        }
        self.moments = moments
    }
}
