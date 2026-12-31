/// Where each column of a row lands, by the heap's alignment rule.
public struct TupleLayout: Sendable {
    public struct Column: Hashable, Sendable {
        public let name: String
        public let type: String
        public let size: Int
        /// At how many bytes' intervals the type can start (`typalign`).
        public let alignment: Int

        public init(_ name: String, _ type: String, size: Int, alignment: Int) {
            self.name = name
            self.type = type
            self.size = size
            self.alignment = alignment
        }

        public static func bool(_ name: String) -> Column { Column(name, "boolean", size: 1, alignment: 1) }
        public static func smallint(_ name: String) -> Column { Column(name, "smallint", size: 2, alignment: 2) }
        public static func int(_ name: String) -> Column { Column(name, "int", size: 4, alignment: 4) }
        public static func bigint(_ name: String) -> Column { Column(name, "bigint", size: 8, alignment: 8) }
        public static func timestamptz(_ name: String) -> Column { Column(name, "timestamptz", size: 8, alignment: 8) }
        public static func uuid(_ name: String) -> Column { Column(name, "uuid", size: 16, alignment: 1) }
    }

    public struct Slot: Sendable, Equatable {
        public let column: Column
        /// In bytes from the start of the tuple.
        public let start: Int
        public let padding: Int
    }

    /// The columns of the chapter's `bad` and `good` tables.
    public static let bad: [Column] = [.bool("a"), .bigint("b"), .bool("c"), .bigint("d"), .bool("e"), .bigint("f"), .smallint("g"), .timestamptz("h")]
    public static let good: [Column] = [.bigint("b"), .bigint("d"), .bigint("f"), .timestamptz("h"), .smallint("g"), .bool("a"), .bool("c"), .bool("e")]

    public let header: Int
    public let slots: [Slot]
    public let bytes: Int

    public init(_ columns: [Column], nulls: Set<String> = []) {
        // 23 fixed bytes, plus one bit per column if any is null, up to the next multiple of 8.
        let bitmap = nulls.isEmpty ? 0 : (columns.count + 7) / 8
        header = Self.aligned(23 + bitmap, to: 8)
        var slots: [Slot] = [], offset = header
        for column in columns where !nulls.contains(column.name) {
            let start = Self.aligned(offset, to: column.alignment)
            slots.append(Slot(column: column, start: start, padding: start - offset))
            offset = start + column.size
        }
        self.slots = slots
        bytes = offset
    }

    public static func aligned(_ offset: Int, to alignment: Int) -> Int { (offset + alignment - 1) / alignment * alignment }

    public var padding: Int { slots.reduce(0) { $0 + $1.padding } }
    /// Each tuple starts at a multiple of 8.
    public var occupied: Int { Self.aligned(bytes, to: 8) }
    /// The 8,192 bytes minus the header, divided by tuples with a 4-byte pointer each.
    public var perPage: Int { (8_192 - 24) / (occupied + 4) }
    public func pages(rows: Int) -> Int { (rows + perPage - 1) / perPage }
}
