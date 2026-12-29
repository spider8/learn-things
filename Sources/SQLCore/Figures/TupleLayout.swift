/// Onde cada coluna de uma linha cai, pela regra de alinhamento do heap.
public struct TupleLayout: Sendable {
    public struct Column: Hashable, Sendable {
        public let name: String
        public let type: String
        public let size: Int
        /// De quantos em quantos bytes o tipo pode começar (`typalign`).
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
        /// Em bytes desde o começo da tupla.
        public let start: Int
        public let padding: Int
    }

    /// As colunas das tabelas `ruim` e `boa` do capítulo.
    public static let bad: [Column] = [.bool("a"), .bigint("b"), .bool("c"), .bigint("d"), .bool("e"), .bigint("f"), .smallint("g"), .timestamptz("h")]
    public static let good: [Column] = [.bigint("b"), .bigint("d"), .bigint("f"), .timestamptz("h"), .smallint("g"), .bool("a"), .bool("c"), .bool("e")]

    public let header: Int
    public let slots: [Slot]
    public let bytes: Int

    public init(_ columns: [Column], nulls: Set<String> = []) {
        // 23 bytes fixos, mais um bit por coluna se alguma for nula, até o próximo múltiplo de 8.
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
    /// Cada tupla começa num múltiplo de 8.
    public var occupied: Int { Self.aligned(bytes, to: 8) }
    /// Os 8.192 bytes menos o cabeçalho, divididos por tuplas com um ponteiro de 4 bytes cada.
    public var perPage: Int { (8_192 - 24) / (occupied + 4) }
    public func pages(rows: Int) -> Int { (rows + perPage - 1) / perPage }
}
