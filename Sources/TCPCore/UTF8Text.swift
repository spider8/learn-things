import Foundation

/// A code point and its bytes in UTF-8, with the marker bits separated from the value bits.
public struct UTF8Point: Equatable, Sendable {
    public struct Byte: Equatable, Sendable {
        public let value: UInt8
        /// `0`, `110`, `1110` or `11110` in the first byte; `10` in the following ones.
        public let prefix: String
        /// What is left of the byte: the code point's bits.
        public let payload: String
    }

    public let scalar: Unicode.Scalar

    public init(_ scalar: Unicode.Scalar) { self.scalar = scalar }

    public var name: String { "U+" + String(format: "%04X", scalar.value) }

    public var bytes: [Byte] {
        let bytes = Array(String(Character(scalar)).utf8)
        return bytes.enumerated().map { i, byte in
            let bits = String(repeating: "0", count: byte.leadingZeroBitCount) + (byte == 0 ? "" : String(byte, radix: 2))
            let prefix = i > 0 ? 2 : bytes.count == 1 ? 1 : bytes.count + 1
            return Byte(value: byte, prefix: String(bits.prefix(prefix)), payload: String(bits.dropFirst(prefix)))
        }
    }

    /// A text's code points. A composed emoji and a letter with a separate accent have more than one.
    public static func points(_ text: String) -> [UTF8Point] { text.unicodeScalars.map(UTF8Point.init) }

    /// JavaScript's `length`: 16-bit units, not characters or bytes.
    public static func javaScriptLength(_ text: String) -> Int { text.utf16.count }
}
