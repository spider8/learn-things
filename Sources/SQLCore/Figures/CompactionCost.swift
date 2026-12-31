/// How much each compaction policy writes and how many runs a read checks. The unit is one full memtable.
package struct CompactionCost: Hashable, Sendable {
    package enum Policy: CaseIterable, Sendable { case tiered, leveled }

    /// The runs of each level, by size. Level `n` holds `ratio^(n+1)`.
    package private(set) var levels: [[Int]] = [[], [], []]
    package private(set) var written = 0
    package let flushes: Int

    package init(_ policy: Policy, ratio: Int, flushes: Int) {
        self.flushes = flushes
        for _ in 0..<flushes {
            written += 1
            switch policy {
            case .tiered:
                levels[0].append(1)
                for n in 0..<2 where levels[n].count == ratio {
                    let merged = levels[n].reduce(0, +)
                    levels[n] = []
                    levels[n + 1].append(merged)
                    written += merged
                }
            case .leveled:
                merge(1, into: 0)
                var capacity = ratio
                for n in 0..<2 {
                    if let size = levels[n].first, size >= capacity {
                        levels[n] = []
                        merge(size, into: n + 1)
                    }
                    capacity *= ratio
                }
            }
        }
    }

    private mutating func merge(_ size: Int, into level: Int) {
        let total = (levels[level].first ?? 0) + size
        levels[level] = [total]
        written += total
    }

    package var runs: Int { levels.reduce(0) { $0 + $1.count } }
    package var amplification: Double { flushes == 0 ? 0 : Double(written) / Double(flushes) }
}
