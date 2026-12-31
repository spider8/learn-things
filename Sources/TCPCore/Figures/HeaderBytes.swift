import Foundation

/// The 16-bit internet checksum (RFC 1071).
package enum InternetChecksum {
    package static func words(_ bytes: [UInt8]) -> [UInt16] {
        stride(from: 0, to: bytes.count, by: 2).map { UInt16(bytes[$0]) << 8 | UInt16($0 + 1 < bytes.count ? bytes[$0 + 1] : 0) }
    }

    /// The sum without folding: it may exceed 16 bits.
    package static func sum(_ words: [UInt16]) -> UInt32 { words.reduce(0) { $0 + UInt32($1) } }

    /// What went past bit 16 wraps back to the start.
    package static func fold(_ sum: UInt32) -> UInt16 {
        var sum = sum
        while sum > 0xFFFF { sum = (sum & 0xFFFF) + (sum >> 16) }
        return UInt16(sum)
    }

    package static func of(_ words: [UInt16]) -> UInt16 { ~fold(sum(words)) }
}

/// ana's first SYN as a real network card would send it: Ethernet, IPv4 and TCP, byte by byte. In
/// the pocket network the headers are objects; the values are those of the Handshake scenario.
package struct SYNFrame: Hashable, Sendable {
    package enum Layer: Hashable, Sendable, CaseIterable { case ethernet, ip, tcp }

    package struct Field: Hashable, Sendable, Identifiable {
        package let id: String
        package let layer: Layer
        /// Where it starts in its header, in bits, and how many it takes.
        package let offset: Int
        package let bits: Int
    }

    package let ethernet: [UInt8]
    package let ip: [UInt8]
    package let tcp: [UInt8]

    /// An Ethernet frame carries at least 46 bytes of payload.
    package static let padding = 6
    package static let trailer = 4

    package init(afterRouter: Bool) {
        ethernet = (afterRouter ? [2, 0, 0, 0, 0, 0x10] + [2, 0, 0, 0, 0, 0x11] : [2, 0, 0, 0, 0, 1] + [2, 0, 0, 0, 0, 2]) + [0x08, 0x00]
        let source: [UInt8] = [10, 0, 0, 2], destination: [UInt8] = [192, 168, 7, 10]
        var tcp: [UInt8] = Self.big(50000, 2) + Self.big(80, 2) + Self.big(4_294_966_796, 4) + Self.big(0, 4)
        tcp += [0x50, 0x02] + Self.big(32000, 2) + [0, 0] + [0, 0]
        let pseudo = source + destination + [0, 6] + Self.big(tcp.count, 2)
        tcp.replaceSubrange(16..<18, with: Self.big(Int(InternetChecksum.of(InternetChecksum.words(pseudo + tcp))), 2))
        self.tcp = tcp
        var ip: [UInt8] = [0x45, 0] + Self.big(20 + tcp.count, 2) + [0, 0, 0x40, 0, afterRouter ? 63 : 64, 6, 0, 0] + source + destination
        ip.replaceSubrange(10..<12, with: Self.big(Int(InternetChecksum.of(InternetChecksum.words(ip))), 2))
        self.ip = ip
    }

    private static func big(_ value: Int, _ bytes: Int) -> [UInt8] {
        (0..<bytes).map { UInt8(truncatingIfNeeded: value >> (8 * (bytes - 1 - $0))) }
    }

    package func bytes(_ layer: Layer) -> [UInt8] {
        switch layer {
        case .ethernet: ethernet
        case .ip: ip
        case .tcp: tcp
        }
    }

    /// The value of a field of up to 48 bits.
    package func value(_ field: Field) -> UInt64 {
        let bytes = bytes(field.layer)
        return (field.offset..<field.offset + field.bits).reduce(0) { $0 << 1 | UInt64(bytes[$1 / 8] >> (7 - $1 % 8) & 1) }
    }

    package static let fields: [Field] = layout(.ethernet, [("to", 48), ("from", 48), ("type", 16)])
        + layout(.ip, [("version", 4), ("ihl", 4), ("tos", 8), ("total", 16), ("id", 16), ("frag", 16), ("ttl", 8), ("protocol", 8), ("ipsum", 16), ("src", 32), ("dst", 32)])
        + layout(.tcp, [("sport", 16), ("dport", 16), ("seq", 32), ("ack", 32), ("offset", 4), ("reserved", 4), ("flags", 8), ("window", 16), ("sum", 16), ("urgent", 16)])

    private static func layout(_ layer: Layer, _ sizes: [(String, Int)]) -> [Field] {
        var offset = 0
        return sizes.map { id, bits in
            defer { offset += bits }
            return Field(id: id, layer: layer, offset: offset, bits: bits)
        }
    }
}

/// How much of the wire is data: a segment of `payload` bytes in an Ethernet frame.
package struct WireCost: Hashable, Sendable {
    package let payload: Int
    package init(payload: Int) { self.payload = payload }

    package static let preamble = 8, ethernet = 14, ip = 20, tcp = 20, trailer = 4, gap = 12
    package static let largest = 1500 - ip - tcp

    package var padding: Int { max(46 - Self.ip - Self.tcp - payload, 0) }
    package var total: Int { Self.preamble + Self.ethernet + Self.ip + Self.tcp + payload + padding + Self.trailer + Self.gap }
    package var efficiency: Double { Double(payload) / Double(total) }
}
