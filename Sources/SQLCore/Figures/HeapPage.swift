/// A heap page as the server maintains it: line pointers, versions with `xmin` and `xmax`, HOT,
/// what `VACUUM` removes, and the leaf of each index. The numbers come from the same rules as the
/// server, and `HeapPageTests` checks them in it.
public struct HeapPage: Equatable, Sendable {
    /// A version of a row. `id` is the order in which it came to be, and doesn't change when the bytes move.
    public struct Version: Equatable, Identifiable, Sendable {
        public let id: Int
        public let row: Int
        public let value: String
        public let xmin: Int
        public var xmax = 0
        /// `t_ctid`: the line pointer of the next version, or its own.
        public var next: Int
        public var offset: Int
        public var heapOnly = false
        public var hotUpdated = false
    }

    public enum Pointer: Equatable, Sendable {
        case normal(Version)
        case redirect(Int)
        case unused
    }

    public struct Entry: Equatable, Identifiable, Sendable {
        public let key: String
        public let row: Int
        public let pointer: Int
        public var id: String { "\(key)-\(pointer)" }
    }

    /// `pointers[0]` is line pointer 1.
    public private(set) var pointers: [Pointer] = []
    /// The leaf of the primary key and, if it exists, that of the index on column `v`.
    public private(set) var primary: [Entry] = []
    public private(set) var byValue: [Entry]?
    public private(set) var upper = Self.size
    private var born = 0

    public static let size = 8192
    static let header = 24, pointerSize = 4

    public init(indexesValue: Bool) { byValue = indexesValue ? [] : nil }

    public var lower: Int { Self.header + Self.pointerSize * pointers.count }
    public var free: Int { upper - lower }

    public var versions: [(pointer: Int, version: Version)] {
        pointers.enumerated().compactMap { i, pointer in
            guard case .normal(let version) = pointer else { return nil }
            return (i + 1, version)
        }
    }

    /// What a query starting now finds, with all transactions committed.
    public var visible: [Version] { versions.map(\.version).filter { $0.xmax == 0 }.sorted { $0.row < $1.row } }

    /// The row a line pointer leads to, directly or through the redirect.
    public func row(at pointer: Int) -> Int? {
        switch pointers[pointer - 1] {
        case .normal(let version): version.row
        case .redirect(let target): row(at: target)
        case .unused: nil
        }
    }

    /// The 24-byte header, an `int`, and a short text (one length byte plus the letters), rounded up to 8.
    static func length(_ value: String) -> Int { (24 + 4 + 1 + value.utf8.count + 7) / 8 * 8 }

    public mutating func insert(_ row: Int, _ value: String, xid: Int) {
        let pointer = place(row, value, xid: xid, heapOnly: false)
        index(row, value, pointer)
    }

    public mutating func update(_ row: Int, _ value: String, xid: Int) {
        guard let (old, before) = versions.first(where: { $0.version.row == row && $0.version.xmax == 0 }) else { return }
        // HOT: no indexed column changed, and the new version fits on the same page (here, it always fits).
        let hot = byValue == nil
        let new = place(row, value, xid: xid, heapOnly: hot)
        var version = before
        version.xmax = xid
        version.next = new
        version.hotUpdated = hot
        pointers[old - 1] = .normal(version)
        if !hot { index(row, value, new) }
    }

    public mutating func delete(_ row: Int, xid: Int) {
        guard let (pointer, before) = versions.first(where: { $0.version.row == row && $0.version.xmax == 0 }) else { return }
        var version = before
        version.xmax = xid
        pointers[pointer - 1] = .normal(version)
    }

    /// Nobody sees the versions with `xmax` anymore: they leave, the indexes lose their entries,
    /// and what remains moves down to the end of the page. The root of a HOT chain becomes a
    /// redirect, because the index points to it.
    public mutating func vacuum() {
        var gone: Set<Int> = []
        for (pointer, version) in versions where version.xmax != 0 {
            var last = version
            while last.hotUpdated, case .normal(let following) = pointers[last.next - 1] { last = following }
            if version.hotUpdated, !version.heapOnly, last.xmax == 0 {
                pointers[pointer - 1] = .redirect(endOfChain(from: version))
            } else {
                gone.insert(pointer)
            }
        }
        for pointer in gone { pointers[pointer - 1] = .unused }
        primary.removeAll { gone.contains($0.pointer) }
        byValue?.removeAll { gone.contains($0.pointer) }
        while case .unused = pointers.last { pointers.removeLast() }

        upper = Self.size
        for i in pointers.indices {
            guard case .normal(var version) = pointers[i] else { continue }
            upper -= Self.length(version.value)
            version.offset = upper
            pointers[i] = .normal(version)
        }
    }

    private func endOfChain(from root: Version) -> Int {
        var pointer = root.next
        while case .normal(let version) = pointers[pointer - 1], version.hotUpdated { pointer = version.next }
        return pointer
    }

    private mutating func place(_ row: Int, _ value: String, xid: Int, heapOnly: Bool) -> Int {
        upper -= Self.length(value)
        born += 1
        let slot = pointers.firstIndex(of: .unused) ?? pointers.count
        let version = Version(id: born, row: row, value: value, xmin: xid, next: slot + 1, offset: upper, heapOnly: heapOnly)
        if slot == pointers.count { pointers.append(.normal(version)) } else { pointers[slot] = .normal(version) }
        return slot + 1
    }

    private mutating func index(_ row: Int, _ value: String, _ pointer: Int) {
        primary = (primary + [Entry(key: "\(row)", row: row, pointer: pointer)]).sorted { ($0.row, $0.pointer) < ($1.row, $1.pointer) }
        byValue = byValue.map { ($0 + [Entry(key: value, row: row, pointer: pointer)]).sorted { ($0.key, $0.pointer) < ($1.key, $1.pointer) } }
    }
}

/// The life of page 0 of `hist` in the figures of chapter 19, one statement per step. The xids start at 10.
public struct HeapPageStory: Sendable {
    public struct Step: Sendable {
        public let sql: String
        public let page: HeapPage
    }

    public let steps: [Step]
    public static let vacuumed = 5

    public init(indexesValue: Bool) {
        var page = HeapPage(indexesValue: indexesValue), steps: [Step] = []
        func add(_ sql: String, _ change: (inout HeapPage) -> Void) {
            change(&page)
            steps.append(Step(sql: sql, page: page))
        }
        add("INSERT INTO hist VALUES (1, 'a'), (2, 'b'), (3, 'c'), (4, 'd')") { page in
            for (row, value) in [(1, "a"), (2, "b"), (3, "c"), (4, "d")] { page.insert(row, value, xid: 10) }
        }
        add("UPDATE hist SET v = 'b2' WHERE id = 2") { $0.update(2, "b2", xid: 11) }
        add("UPDATE hist SET v = 'b3' WHERE id = 2") { $0.update(2, "b3", xid: 12) }
        add("UPDATE hist SET v = 'c2' WHERE id = 3") { $0.update(3, "c2", xid: 13) }
        add("DELETE FROM hist WHERE id = 4") { $0.delete(4, xid: 14) }
        add("VACUUM hist") { $0.vacuum() }
        add("INSERT INTO hist VALUES (5, 'e')") { $0.insert(5, "e", xid: 15) }
        add("UPDATE hist SET v = 'a2' WHERE id = 1") { $0.update(1, "a2", xid: 16) }
        self.steps = steps
    }
}
