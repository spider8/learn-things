import Foundation

/// A tuple of `c33.sample` read by what the catalog says about each column, as `heap_deform_tuple` does.
package struct TupleReading: Hashable, Sendable {
    package enum Catalog: CaseIterable, Sendable { case real, wideID, integerName }

    package struct Column: Hashable, Sendable {
        package let name: String, type: String
        /// `attlen`; −1 is text, which carries its size in the data itself.
        package let length: Int
        package let align: Character
    }

    package enum Value: Hashable, Sendable {
        case null, read(String)
        /// The text header makes no sense: it speaks of a value stored outside or of a size that
        /// doesn't fit in the tuple.
        case external, beyond(Int)
    }

    package struct Field: Hashable, Sendable {
        package let column: Column
        /// The bytes skipped for alignment, and those of the column.
        package let padding: Range<Int>, bytes: Range<Int>
        package let value: Value
        package var broken: Bool { if case .read = value { false } else { value != .null } }
    }

    package static let tuples: [(bytes: [UInt8], bits: String?)] = [
        (hex("0100000009416e610100000000000000dc05000000000000"), nil),
        (hex("02000000174272756e6f204c696d6100f9ffffffffffffff"), "1101"),
        (hex("0300000030030000") + [UInt8](repeating: 0x78, count: 200) + hex("0000000000000000001a711802000000"), nil),
    ]

    package let bytes: [UInt8]
    package let fields: [Field]

    package init(tuple: Int, catalog: Catalog) {
        let (bytes, bits) = Self.tuples[tuple]
        self.bytes = bytes
        let columns = [
            catalog == .wideID ? Column(name: "id", type: "bigint", length: 8, align: "d") : Column(name: "id", type: "int4", length: 4, align: "i"),
            catalog == .integerName ? Column(name: "name", type: "int4", length: 4, align: "i") : Column(name: "name", type: "text", length: -1, align: "i"),
            Column(name: "active", type: "bool", length: 1, align: "c"),
            Column(name: "total", type: "bigint", length: 8, align: "d"),
        ]
        var at = 0, fields: [Field] = []
        for (i, column) in columns.enumerated() {
            if let bits, Array(bits)[i] == "0" {
                fields.append(Field(column: column, padding: at..<at, bytes: at..<at, value: .null))
                continue
            }
            let width = switch column.align { case "c": 1; case "i": 4; default: 8 }
            // A text with a 1-byte header is not aligned, and the header is never zero.
            let start = column.length == -1 && at < bytes.count && bytes[at] != 0 ? at : (at + width - 1) / width * width
            let (length, value) = Self.read(bytes, at: start, column)
            fields.append(Field(column: column, padding: min(at, bytes.count)..<min(start, bytes.count), bytes: min(start, bytes.count)..<min(start + length, bytes.count), value: value))
            if fields.last!.broken { break }
            at = start + length
        }
        self.fields = fields
    }

    private static func read(_ bytes: [UInt8], at start: Int, _ column: Column) -> (Int, Value) {
        if column.length > 0 {
            guard start + column.length <= bytes.count else { return (bytes.count - start, .beyond(column.length)) }
            let raw = bytes[start..<start + column.length].reversed().reduce(UInt64(0)) { $0 << 8 | UInt64($1) }
            let text = switch column.type {
            // Like the server: any byte other than zero is true.
            case "bool": raw != 0 ? "true" : "false"
            case "int4": String(Int32(truncatingIfNeeded: raw))
            default: String(Int64(bitPattern: raw))
            }
            return (column.length, .read(text))
        }
        let first = bytes[start]
        if first == 1 { return (1, .external) }
        let short = first & 1 == 1
        let size = short ? Int(first >> 1) : bytes[start..<start + 4].reversed().reduce(0) { $0 << 8 | Int($1) } >> 2
        guard start + size <= bytes.count else { return (short ? 1 : 4, .beyond(size)) }
        return (size, .read(String(decoding: bytes[(start + (short ? 1 : 4))..<start + size], as: UTF8.self)))
    }

    private static func hex(_ text: String) -> [UInt8] {
        stride(from: 0, to: text.count, by: 2).map { UInt8(text.dropFirst($0).prefix(2), radix: 16)! }
    }
}
