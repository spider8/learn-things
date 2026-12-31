import Foundation

/// IPv4 addresses as 32-bit numbers, for the router and NAT figures.
package enum IPv4 {
    package static func number(_ text: String) -> UInt32 {
        text.split(separator: ".").reduce(0) { $0 << 8 | UInt32($1)! }
    }

    package static func text(_ number: UInt32) -> String {
        [24, 16, 8, 0].map { String(number >> $0 & 0xFF) }.joined(separator: ".")
    }

    /// The first bit where the two differ, counting from 1; `nil` if the first `length` are equal.
    package static func mismatch(_ a: UInt32, _ b: UInt32, length: Int) -> Int? {
        let bit = (a ^ b).leadingZeroBitCount
        return bit < length ? bit + 1 : nil
    }
}

/// A router that swaps the inside address for its own, and the port for a free one.
package struct AddressTranslator: Hashable, Sendable {
    package struct Endpoint: Hashable, Sendable {
        package let ip: String
        package let port: Int
        package init(_ ip: String, _ port: Int) { self.ip = ip; self.port = port }
        package var text: String { "\(ip):\(port)" }
    }

    package struct Row: Hashable, Sendable {
        package let inside: Endpoint
        package let outside: Endpoint
        package let remote: Endpoint
    }

    package let address: String
    package private(set) var rows: [Row] = []
    private var nextPort: Int

    package init(address: String, firstPort: Int) {
        self.address = address
        nextPort = firstPort
    }

    /// The sender the datagram leaves with; the first time creates the row.
    package mutating func leave(from inside: Endpoint, to remote: Endpoint) -> Endpoint {
        if let row = rows.first(where: { $0.inside == inside && $0.remote == remote }) { return row.outside }
        let row = Row(inside: inside, outside: Endpoint(address, nextPort), remote: remote)
        nextPort += 1
        rows.append(row)
        return row.outside
    }

    /// Who on the inside gets what arrived from outside; with no row, nobody.
    package func enter(from remote: Endpoint, to outside: Endpoint) -> Endpoint? {
        rows.first { $0.outside == outside && $0.remote == remote }?.inside
    }
}
