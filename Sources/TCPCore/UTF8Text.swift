import Foundation

/// Um ponto de código e os bytes dele em UTF-8, com os bits de marcação separados dos do valor.
public struct UTF8Point: Equatable, Sendable {
    public struct Byte: Equatable, Sendable {
        public let value: UInt8
        /// `0`, `110`, `1110` ou `11110` no primeiro byte; `10` nos seguintes.
        public let prefix: String
        /// O que sobra do byte: os bits do ponto de código.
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

    /// Os pontos de um texto. Um emoji composto e uma letra com acento separado têm mais de um.
    public static func points(_ text: String) -> [UTF8Point] { text.unicodeScalars.map(UTF8Point.init) }

    /// O `length` do JavaScript: unidades de 16 bits, e não caracteres nem bytes.
    public static func javaScriptLength(_ text: String) -> Int { text.utf16.count }
}
