/// The leaves of a B-tree as keys arrive, in order or at random (chapter 12). A simulation with the
/// capacities of 8 kB pages; `ModelingFigureTests` compares it with the real indexes.
public struct LeafGrowth: Sendable {
    public enum Key: String, CaseIterable, Sendable {
        case bigint, v4 = "uuid v4", v7 = "uuid v7"

        /// How many keys fit in a leaf, and how many stay in the one that splits at the end of the
        /// index (`fillfactor` 90).
        var capacity: (full: Int, packed: Int) { self == .bigint ? (406, 366) : (290, 261) }
    }

    public struct Moment: Sendable {
        public let rows: Int
        /// How full each leaf is, from left to right.
        public let fill: [Double]
        /// The leaves where the last 100 keys landed.
        public let touched: Set<Int>
        public var average: Double { fill.reduce(0, +) / Double(fill.count) }
    }

    public static let step = 2_500
    public static let last = 50_000
    public let key: Key
    /// One every 2,500 inserts.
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
