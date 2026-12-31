/// A search on the primary key of `events`, page by page, the way `CREATE INDEX` left it: 547
/// leaves of 366 keys, two internal pages, and a root. `BTreeWalkTests` compares the tree with
/// `pageinspect` and the counts with the server's `Buffers`.
public struct BTreeWalk: Sendable {
    public enum Query: Hashable, Sendable {
        case one(Int)
        case range(Int, Int)
        case list([Int])

        public var condition: String {
            switch self {
            case .one(let id): "id = \(id)"
            case .range(let a, let b): "id BETWEEN \(a) AND \(b)"
            case .list(let ids): "id IN (\(ids.map(String.init).joined(separator: ", ")))"
            }
        }

        var ids: [ClosedRange<Int>] {
            switch self {
            case .one(let id): [id...id]
            case .range(let a, let b): [a...b]
            case .list(let ids): ids.sorted().map { $0...$0 }
            }
        }
    }

    public enum Level: Int, Sendable { case root, inner, leaf, table }

    public struct Step: Sendable {
        /// The level read at this step; nil before starting.
        public var level: Level?
        /// The first key of the descent in progress.
        public var key: Int
        /// The internal page (0 or 1) and the leaf (0 to 546) of the path.
        public var inner: Int
        public var leaf: Int
        /// The keys used from the leaf (none, if the id doesn't exist), and the table pages read so
        /// far, in order.
        public var matches: ClosedRange<Int>?
        public var heap: [Int] = []
        public var descents = 0
        public var indexPages = 0
        /// This leaf was reached through the sibling link, not through a descent.
        public var followed = false
        public var pages: Int { indexPages + heap.count }
    }

    public static let keysPerLeaf = 366
    public static let leaves = (EventsTable.rows + keysPerLeaf - 1) / keysPerLeaf
    /// The file pages where the root and the two internal pages live, and how many leaves the first
    /// internal page points to.
    public static let root = 290
    public static let inners = [3, 289]
    public static let firstInnerLeaves = 284

    /// The leaf where the id is or, if it doesn't exist, where it would be: the first or the last.
    public static func leaf(of id: Int) -> Int { (min(max(id, 1), EventsTable.rows) - 1) / keysPerLeaf }
    public static func inner(of leaf: Int) -> Int { leaf < firstInnerLeaves ? 0 : 1 }
    /// The smallest key of a leaf: it is the one the parent stores as the separator.
    public static func firstKey(_ leaf: Int) -> Int { leaf * keysPerLeaf + 1 }
    public static func keys(_ leaf: Int) -> ClosedRange<Int> { firstKey(leaf)...min(firstKey(leaf + 1) - 1, EventsTable.rows) }
    /// The page number in the file: `CREATE INDEX` wrote the internal pages and the root among the leaves.
    public static func block(_ leaf: Int) -> Int {
        let straight = leaf + 1
        return straight < inners[0] ? straight : straight + 1 < inners[1] ? straight + 1 : straight + 3
    }

    public let query: Query
    public let steps: [Step]

    public init(_ query: Query) {
        self.query = query
        let table = EventsTable.shared
        let wanted = query.ids
        func first(_ key: Int) -> Step { Step(key: key, inner: Self.inner(of: Self.leaf(of: key)), leaf: Self.leaf(of: key)) }
        var now = first(wanted[0].lowerBound), steps = [now], index = 0
        func enter(_ level: Level) {
            now.level = level
            if level == .root { now.descents += 1 }
            if level != .table { now.indexPages += 1 }
            steps.append(now)
        }
        while index < wanted.count {
            let start = wanted[index].lowerBound
            var fresh = first(start)
            (fresh.heap, fresh.descents, fresh.indexPages) = (now.heap, now.descents, now.indexPages)
            now = fresh
            enter(.root)
            enter(.inner)
            // The following keys in the list that live in the same leaf come out in the same descent.
            var last = index
            while last + 1 < wanted.count, Self.leaf(of: wanted[last + 1].lowerBound) == now.leaf { last += 1 }
            let end = wanted[last].upperBound
            guard (1...EventsTable.rows).contains(start) else {
                enter(.leaf)
                break
            }
            var from = start
            while true {
                now.matches = from...min(end, Self.keys(now.leaf).upperBound)
                enter(.leaf)
                let hits = last > index ? wanted[index...last].map(\.lowerBound) : Array(now.matches!)
                for page in hits.map(table.page) where !now.heap.contains(page) { now.heap.append(page) }
                enter(.table)
                guard Self.keys(now.leaf).upperBound < end else { break }
                from = Self.keys(now.leaf).upperBound + 1
                now.leaf += 1
                now.followed = true
            }
            index = last + 1
        }
        self.steps = steps
    }
}
