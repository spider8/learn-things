import LearnCore

/// What a mask does to a byte.
package enum BitOperation: String, CaseIterable, Sendable {
    case on, off, flip, look

    package var code: String {
        switch self {
        case .on: "byte | mask"
        case .off: "byte & ~mask"
        case .flip: "byte ^ mask"
        case .look: "byte & mask"
        }
    }

    package func callAsFunction(_ byte: UInt8, _ mask: UInt8) -> UInt8 {
        switch self {
        case .on: byte | mask
        case .off: byte & ~mask
        case .flip: byte ^ mask
        case .look: byte & mask
        }
    }
}

/// The eight flags of TCP, from the bit worth 128 to the one worth 1.
package enum TCPFlags {
    package static let names = ["CWR", "ECE", "URG", "ACK", "PSH", "RST", "SYN", "FIN"]

    package static func on(_ byte: UInt8) -> [String] {
        names.indices.filter { byte & (128 >> UInt8($0)) != 0 }.map { names[$0] }
    }
}

/// A 16-bit number in the two byte orders.
package struct SplitNumber: Hashable, Sendable {
    package let value: Int
    package var high: Int { value / 256 }
    package var low: Int { value % 256 }
    /// What comes out when the bytes are read in the other order.
    package var swapped: Int { low * 256 + high }

    package init(_ value: Int) { self.value = value }
}
