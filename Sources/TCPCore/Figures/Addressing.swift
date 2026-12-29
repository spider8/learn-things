import Foundation

/// Endereços IPv4 como números de 32 bits, para as figuras do roteador e do NAT.
package enum IPv4 {
    package static func number(_ text: String) -> UInt32 {
        text.split(separator: ".").reduce(0) { $0 << 8 | UInt32($1)! }
    }

    package static func text(_ number: UInt32) -> String {
        [24, 16, 8, 0].map { String(number >> $0 & 0xFF) }.joined(separator: ".")
    }

    /// O primeiro bit em que os dois diferem, a contar de 1; `nil` se os `length` primeiros são iguais.
    package static func mismatch(_ a: UInt32, _ b: UInt32, length: Int) -> Int? {
        let bit = (a ^ b).leadingZeroBitCount
        return bit < length ? bit + 1 : nil
    }
}

/// Um roteador que troca o endereço de dentro pelo seu, e a porta por uma livre.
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

    /// O remetente com que o datagrama sai; a primeira vez cria a linha.
    package mutating func leave(from inside: Endpoint, to remote: Endpoint) -> Endpoint {
        if let row = rows.first(where: { $0.inside == inside && $0.remote == remote }) { return row.outside }
        let row = Row(inside: inside, outside: Endpoint(address, nextPort), remote: remote)
        nextPort += 1
        rows.append(row)
        return row.outside
    }

    /// Para quem de dentro vai o que chegou de fora; sem linha, ninguém.
    package func enter(from remote: Endpoint, to outside: Endpoint) -> Endpoint? {
        rows.first { $0.outside == outside && $0.remote == remote }?.inside
    }
}
