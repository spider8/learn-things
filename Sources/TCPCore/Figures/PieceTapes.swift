import Foundation

/// The `Reassembler` byte by byte, with the fate of each byte of the last `insert`. The indexes are
/// the stream's.
package struct ReassemblyTape: Hashable, Sendable {
    package enum Fate: Hashable, Sendable, CaseIterable {
        /// It had already left, or was already stored.
        case known
        case queued
        case held
        case outside
    }

    package enum Cell: Hashable, Sendable { case empty, held, queued, read }

    package struct Piece: Hashable, Sendable {
        package let bytes: Range<Int>
        package let last: Bool
    }

    package static let text = Array("abcdefghij").map(String.init)
    package static let pieces = [Piece(bytes: 0..<4, last: false), Piece(bytes: 2..<6, last: false), Piece(bytes: 6..<8, last: false), Piece(bytes: 8..<10, last: true)]
    package static let capacity = 9

    private var end = ReceivingEnd(capacity: capacity)
    /// The fate of each byte of the last `insert`; a byte that was waiting and left now counts as `queued`.
    package private(set) var fates: [Int: Fate] = [:]
    package private(set) var inserted: Piece?

    package init() {}

    package var bytesPushed: Int { end.pushed }
    package var bytesPending: Int { end.pending.reduce(0) { $0 + $1.count } }
    package var popped: Int { end.popped }
    /// The first index that doesn't fit.
    package var limit: Int { end.limit }
    package var closed: Bool { end.closed }

    package func cell(_ index: Int) -> Cell {
        if index < end.popped { return .read }
        if index < end.pushed { return .queued }
        return end.pending.contains { $0.contains(index + 1) } ? .held : .empty
    }

    package mutating func insert(_ piece: Piece) {
        let before = self
        end.absorb(piece.bytes.lowerBound + 1, length: piece.bytes.count, fin: piece.last)
        inserted = piece
        fates = [:]
        for index in piece.bytes {
            fates[index] = before.cell(index) != .empty ? .known : index >= before.limit ? .outside : index < bytesPushed ? .queued : .held
        }
        for index in before.bytesPushed..<max(bytesPushed, before.bytesPushed) { fates[index] = .queued }
    }

    package mutating func read() {
        _ = end.read(upTo: .max)
        fates = [:]
        inserted = nil
    }
}

/// The course's `TCPSender` with a 6-byte stream: SYN and FIN take one number each, and nothing is lost.
package struct SendingTape: Hashable, Sendable {
    package struct Segment: Hashable, Sendable {
        package let seq: Int
        package let syn: Bool
        package let payload: String
        package let fin: Bool
        package var length: Int { payload.count + (syn ? 1 : 0) + (fin ? 1 : 0) }
    }

    package static let text = "GET /a"
    /// SYN, the bytes and FIN.
    package static let total = text.count + 2

    package private(set) var acked = 0
    package private(set) var next = 0
    package private(set) var window = 1

    package init() {}

    /// How far one may send: a zero window counts as 1.
    package var edge: Int { acked + max(window, 1) }

    package mutating func push() -> Segment? {
        guard next < min(edge, Self.total) else { return nil }
        let syn = next == 0, first = max(next, 1), room = edge - first
        let payload = String(Self.text.dropFirst(first - 1).prefix(room))
        let segment = Segment(seq: next, syn: syn, payload: payload, fin: first - 1 + payload.count == Self.text.count && room > payload.count)
        next += segment.length
        return segment
    }

    /// An ack arrives for everything in flight, with the new window.
    package mutating func acknowledge(window: Int) {
        acked = next
        self.window = window
    }
}

/// The computation `(destino ^ prefixo) >>> (32 - n)`, as JavaScript does it.
package struct PrefixCheck: Hashable, Sendable {
    package let destination: UInt32
    package let prefix: UInt32
    package let length: Int

    package init(_ destination: String, against prefix: String, length: Int) {
        self.destination = IPv4.number(destination)
        self.prefix = IPv4.number(prefix)
        self.length = length
    }

    package var difference: UInt32 { destination ^ prefix }
    /// How many places the difference actually shifts: JavaScript only looks at the low 5 bits of
    /// the shift amount, and 32 becomes 0.
    package var shift: Int { (32 - length) & 31 }
    package var result: UInt32 { difference >> shift }
    package var matches: Bool { length == 0 || result == 0 }
}
