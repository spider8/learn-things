/// A B-tree index over an `int` without repeats, split the way `nbtree` splits it: how many keys
/// fit in a leaf, where it splits, and which block number is born. It keeps the leaves and their
/// parent, which is enough up to about 400 × 366 integers.
package struct IntIndex: Equatable, Sendable {
    package struct Leaf: Equatable, Sendable, Identifiable {
        /// The block number.
        package let id: Int
        package fileprivate(set) var keys: [Int]
        /// The *high key*: the first key that already lives in the neighbor. The rightmost leaf has none.
        package fileprivate(set) var high: Int?
        /// What takes up room in the page: the keys and the *high key*.
        package var items: Int { keys.count + (high == nil ? 0 : 1) }
    }

    /// 8,192 bytes minus the headers gives 8,152; each entry spends 16 plus 4 for its pointer.
    package static let capacity = 407

    package private(set) var leaves = [Leaf(id: 1, keys: [])]
    /// The parent's block. With a single leaf there is no parent: it is the root.
    package private(set) var root: Int?
    /// The leaf born in the last split.
    package private(set) var newest: Int?

    package init() {}

    package init(_ keys: some Sequence<Int>) { for key in keys { insert(key) } }

    package var levels: Int { root == nil ? 1 : 2 }
    package var count: Int { leaves.reduce(0) { $0 + $1.keys.count } }
    /// How much of the leaves is occupied, from 0 to 1.
    package var fill: Double { Double(leaves.reduce(0) { $0 + $1.items }) / Double(leaves.count * Self.capacity) }

    package mutating func insert(_ key: Int) {
        let at = leaves.firstIndex { $0.high.map { key < $0 } ?? true }!
        var keys = leaves[at].keys
        keys.insert(key, at: keys.partition { $0 >= key })
        guard keys.count + (leaves[at].high == nil ? 0 : 1) > Self.capacity else {
            leaves[at].keys = keys
            return
        }
        // When the root is a leaf, the neighbor gets the next block, and the parent, the one after it.
        let block = (leaves.map(\.id) + [root ?? 0]).max()! + 1
        if root == nil { root = block + 1 }
        let cut = Self.cut(keys.count, rightmost: leaves[at].high == nil)
        let right = Leaf(id: block, keys: Array(keys[cut...]), high: leaves[at].high)
        leaves[at].keys = Array(keys[..<cut])
        leaves[at].high = keys[cut]
        leaves.insert(right, at: at + 1)
        newest = block
    }

    /// How many keys stay on the left. The rightmost leaf fills up to 90% (the `fillfactor`); the
    /// others split where the two halves are left with the most similar space.
    package static func cut(_ count: Int, rightmost: Bool) -> Int {
        let page = 8152.0, entry = 20.0
        func imbalance(_ left: Int) -> Double {
            // The left one also keeps the new high key, with 8 bytes of slack for the row address.
            let leftFree = page - entry * Double(left + 1) - 8
            let rightFree = page - entry * Double(count - left) - (rightmost ? 0 : entry)
            guard leftFree >= 0, rightFree >= 0 else { return .infinity }
            return abs(rightmost ? 0.9 * leftFree - 0.1 * rightFree : leftFree - rightFree)
        }
        return (1..<count).min { imbalance($0) < imbalance($1) }!
    }
}

private extension Array where Element == Int {
    /// The position of the first key that satisfies it, with the array in order.
    func partition(_ past: (Int) -> Bool) -> Int {
        var low = 0, high = count
        while low < high {
            let middle = (low + high) / 2
            if past(self[middle]) { high = middle } else { low = middle + 1 }
        }
        return low
    }
}

/// The first split of the chapter's `sp` table: 2,000 even keys, and then the odd ones starting at 3.
package struct SplitStory: Sendable {
    package let before: IntIndex
    package let full: IntIndex
    package let after: IntIndex
    /// The key that didn't fit.
    package let extra: Int
    /// The first key that changes leaf: it becomes the left one's *high key* and the separator in the parent.
    package let separator: Int

    package init() {
        before = IntIndex(stride(from: 2, through: 4000, by: 2))
        var index = before, key = 3
        while index.leaves[0].items < IntIndex.capacity { index.insert(key); key += 2 }
        (full, extra) = (index, key)
        index.insert(key)
        after = index
        separator = index.leaves[0].high!
    }
}

/// The same set of keys arriving in two orders.
package struct IndexGrowth: Sendable {
    package enum Order: CaseIterable, Sendable { case ascending, shuffled }

    package struct Moment: Sendable {
        package let count: Int
        package let index: IntIndex
        /// The leaf born in the last split, from left to right.
        package let newest: Int?
    }

    package static let stops = [100, 300, 407, 408, 500, 774, 1000, 1500, 2000, 3000, 4000, 5000, 6000, 7000, 8000, 9000, 10000]
    package static let ascending = IndexGrowth(.ascending)
    package static let shuffled = IndexGrowth(.shuffled)

    package let moments: [Moment]

    private init(_ order: Order) {
        var index = IntIndex(), arrived = 0
        moments = Self.stops.map { stop in
            // Each stop is a table filled from scratch: the shuffled order depends on how many keys
            // there are.
            if order == .shuffled { (index, arrived) = (IntIndex(), 0) }
            let keys = order == .ascending ? Array(arrived + 1...stop) : (1...stop).sorted { PostgresHash.int4($0) < PostgresHash.int4($1) }
            for key in keys { index.insert(key) }
            arrived = stop
            let newest = index.newest
            return Moment(count: stop, index: index, newest: index.leaves.firstIndex { $0.id == newest })
        }
    }
}
