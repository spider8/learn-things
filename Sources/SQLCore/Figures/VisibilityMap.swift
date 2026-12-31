/// The all-visible bit of each page of a table, and how many index entries an index-only scan needs
/// to check in the heap. `VisibilityMapTests` repeats the same updates in the server.
public struct VisibilityMap: Equatable, Sendable {
    public private(set) var allVisible: [Bool]
    /// Index entries that lead to each page, not counting the dead ones a read has already discarded.
    public private(set) var entries: [Int]
    /// How many versions still fit on each page, and the dead ones the next `VACUUM` removes.
    private var room: [Int]
    private var dead: [Int]
    /// Dead entries that the next read still finds.
    private var fresh: [Int]

    /// - rows: how many rows each page has; the last one may not be full.
    public init(rows: [Int], capacity: Int) {
        allVisible = rows.map { _ in true }
        entries = rows
        room = rows.map { capacity - $0 }
        dead = rows.map { _ in 0 }
        fresh = dead
    }

    /// `map`, from chapter 19: 2,000 rows of two `int`, 226 per page.
    public static let mapa = VisibilityMap(rows: Array(repeating: 226, count: 8) + [192], capacity: 226)

    /// The `Heap Fetches` of a read now: only those pointing to an all-visible page skip the heap.
    public var heapFetches: Int { allVisible.indices.filter { !allVisible[$0] }.reduce(0) { $0 + entries[$1] + fresh[$1] } }

    /// The read marks the dead entries it found, and the next one no longer goes through them.
    public mutating func read() { fresh = fresh.map { _ in 0 } }

    /// Changes a row on the page, in a column without an index. The new version stays on the same
    /// page if it fits (HOT) and, if not, goes to the last one, with a new entry in the index. The
    /// bit is cleared even if the transaction is rolled back. Returns the page where the new
    /// version ended up.
    @discardableResult public mutating func update(page: Int, undone: Bool) -> Int {
        let target = room[page] > 0 ? page : room.count - 1
        allVisible[page] = false
        allVisible[target] = false
        room[target] -= 1
        dead[undone ? target : page] += 1
        guard target != page else { return target }
        fresh[undone ? target : page] += 1
        if !undone {
            entries[page] -= 1
            entries[target] += 1
        }
        return target
    }

    public mutating func vacuum() {
        for i in room.indices {
            room[i] += dead[i]
            dead[i] = 0
            fresh[i] = 0
            allVisible[i] = true
        }
    }
}
