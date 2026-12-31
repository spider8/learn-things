import Foundation
import LearnCore

// What the HTTP figures show about bytes: where each part starts and ends. The tests check each
// computation against the reference pieces in http.ts or against HTTPMessage.

/// The pocket network's `GET /` request, delivered in chunks to the mold of all the pieces: it
/// arrived, the piece tries, and says how many bytes it used.
public enum RequestFeed {
    public static let request = "GET / HTTP/1.1\r\nHost: 192.168.7.10\r\nUser-Agent: ana/1.0\r\nAccept: */*\r\n\r\n"

    /// The request's lines, each with its CRLF, in byte positions.
    public static let lines: [Range<Int>] = {
        var ranges: [Range<Int>] = [], start = 0
        let bytes = Array(request.utf8)
        for i in bytes.indices where bytes[i] == 10 {
            ranges.append(start..<i + 1)
            start = i + 1
        }
        return ranges
    }()

    public struct Step: Equatable, Sendable {
        /// How many bytes have arrived, since the start of the request.
        public let arrived: Int
        /// How many have been used, counting this step.
        public let consumed: Int
        /// What this step's call used; nil when the step is only the arrival of a chunk.
        public let used: Int?
        /// How many bytes the chunk that just arrived brought.
        public let brought: Int
    }

    /// - cuts: positions where the network cuts the stream, between 1 and the size minus 1.
    /// - merged: the arrival and the first call in a single step, for the one-byte-at-a-time case.
    public static func steps(cuts: Set<Int>, merged: Bool = false) -> [Step] {
        let total = request.utf8.count
        var steps: [Step] = [], arrived = 0, consumed = 0
        for edge in cuts.filter({ (1..<total).contains($0) }).sorted() + [total] {
            let brought = edge - arrived
            arrived = edge
            if !merged { steps.append(Step(arrived: arrived, consumed: consumed, used: nil, brought: brought)) }
            var first = true
            while consumed < total {
                let line = lines.first { $0.lowerBound == consumed }!
                let used = line.upperBound <= arrived ? line.count : 0
                // Empty buffer: no reason to call the piece again.
                if used == 0, consumed == arrived { break }
                consumed += used
                steps.append(Step(arrived: arrived, consumed: consumed, used: used, brought: first && merged ? brought : 0))
                first = false
                if used == 0 { break }
            }
        }
        return steps
    }
}

/// The three `send` calls of the TCP and UDP comparison, and what each `recv` returns.
public enum SocketReads {
    public static let sends = ["AAA", "BB", "CCCCCC"]

    public enum Mishap: CaseIterable, Sendable { case none, lost, swapped }

    public struct Read: Equatable, Sendable {
        public let bytes: String
        /// What the too-small `recv` threw away (UDP only).
        public let cut: String
    }

    /// TCP retransmits and reorders before delivering: the mishap changes nothing.
    public static func tcp(size: Int) -> [Read] {
        let all = Array(sends.joined())
        return stride(from: 0, to: all.count, by: size).map { Read(bytes: String(all[$0..<min($0 + size, all.count)]), cut: "") }
    }

    /// Each `recv` takes a whole datagram off the queue; what doesn't fit in it is lost.
    public static func udp(size: Int, _ mishap: Mishap) -> [Read] {
        let arrived = switch mishap {
        case .none: sends
        case .lost: [sends[0], sends[2]]
        case .swapped: [sends[0], sends[2], sends[1]]
        }
        return arrived.map { Read(bytes: String($0.prefix(size)), cut: String($0.dropFirst(size))) }
    }
}

/// Where the body ends, following the order of RFC 9112, section 6.3.
public struct BodyLength: Hashable, Sendable {
    public enum Length: CaseIterable, Sendable { case none, five, conflicting, malformed }
    public enum Answer: CaseIterable, Sendable { case ok, noContent, notModified, toHead }

    public enum Question: Int, CaseIterable, Sendable { case neverHasBody, chunked, length, validLength, response }
    public enum Verdict: Equatable, Sendable { case noBody, untilZeroChunk, bytes(Int), untilClose, refuse, broken }

    public var isResponse = false
    public var answer = Answer.ok
    public var chunked = false
    public var length = Length.none

    public init(isResponse: Bool = false, answer: Answer = .ok, chunked: Bool = false, length: Length = .none) {
        self.isResponse = isResponse
        self.answer = answer
        self.chunked = chunked
        self.length = length
    }

    /// The questions asked, in order, with each one's answer, and where they lead.
    public var path: (asked: [(question: Question, yes: Bool)], verdict: Verdict) {
        var asked: [(Question, Bool)] = []
        func ask(_ question: Question, _ yes: Bool) -> Bool {
            asked.append((question, yes))
            return yes
        }
        // Only a response can be one of those that never have a body.
        if ask(.neverHasBody, isResponse && answer != .ok) { return (asked, .noBody) }
        if ask(.chunked, chunked) {
            // In a request, the two together are rejected; in a response, Transfer-Encoding wins.
            return (asked, !isResponse && length != .none ? .refuse : .untilZeroChunk)
        }
        if ask(.length, length != .none) {
            let valid = ask(.validLength, length == .five)
            return (asked, valid ? .bytes(5) : isResponse ? .broken : .refuse)
        }
        let endsByClosing = ask(.response, isResponse)
        return (asked, endsByClosing ? .untilClose : .noBody)
    }

    /// The field lines the learner switched on, as they go on the wire.
    public var fields: [String] {
        let lengths = switch length {
        case .none: [String]()
        case .five: ["Content-Length: 5"]
        case .conflicting: ["Content-Length: 5", "Content-Length: 6"]
        case .malformed: ["Content-Length: 5x"]
        }
        return (chunked ? ["Transfer-Encoding: chunked"] : []) + lengths
    }
}

/// The bytes of a smuggled request on the connection between the proxy and the server, with the
/// next request behind, and what each reader makes of them.
public struct Smuggling: Hashable, Sendable {
    public enum Attack: CaseIterable, Sendable {
        /// `Content-Length` and `Transfer-Encoding` together.
        case bothFields
        /// A space before the colon: `Content-Length : 24`.
        case spaceBeforeColon
    }

    /// Which field the reader takes the body size from; with the space, whether it accepts or
    /// ignores the field.
    public enum Reader: CaseIterable, Sendable { case contentLength, other }

    public enum Role: Equatable, Sendable { case head, body, smuggled, next, refused }

    /// A span of the stream in one reading: which request it belongs to and what role it has.
    public struct Span: Equatable, Sendable {
        public let role: Role
        public let range: Range<Int>
    }

    public let attack: Attack

    public init(_ attack: Attack) { self.attack = attack }

    /// The stream's lines. The attack's last one has no CRLF: the next request sticks to it.
    public var lines: [String] {
        let smuggled = ["GET /admin HTTP/1.1\r\n", "X: "]
        let head = switch attack {
        case .bothFields: ["POST / HTTP/1.1\r\n", "Host: web\r\n", "Content-Length: 29\r\n", "Transfer-Encoding: chunked\r\n", "\r\n", "0\r\n", "\r\n"]
        case .spaceBeforeColon: ["POST / HTTP/1.1\r\n", "Host: web\r\n", "Content-Length : 24\r\n", "\r\n"]
        }
        return head + smuggled + Self.next
    }

    /// bia's request, which the proxy then sends on the same connection.
    public static let next = ["GET / HTTP/1.1\r\n", "Host: web\r\n", "\r\n"]

    public var stream: String { lines.joined() }
    private var headEnd: Int { lines[...lines.firstIndex(of: "\r\n")!].joined().utf8.count }
    private var attackEnd: Int { stream.utf8.count - Self.next.joined().utf8.count }

    /// Where the first request's body ends for this reader.
    public func bodyEnd(_ reader: Reader) -> Int {
        switch (attack, reader) {
        case (.bothFields, .contentLength): headEnd + 29
        case (.bothFields, .other): headEnd + "0\r\n\r\n".utf8.count
        case (.spaceBeforeColon, .contentLength): headEnd + 24
        case (.spaceBeforeColon, .other): headEnd
        }
    }

    public func spans(_ reader: Reader, strict: Bool) -> [Span] {
        let total = stream.utf8.count
        // Whoever rejects the ambiguous one answers 400 and closes: nothing after the headers is read.
        if strict { return [Span(role: .head, range: 0..<headEnd), Span(role: .refused, range: headEnd..<total)] }
        let end = bodyEnd(reader)
        let body = end > headEnd ? [Span(role: .body, range: headEnd..<end)] : []
        let rest = end == attackEnd ? Role.next : .smuggled
        return [Span(role: .head, range: 0..<headEnd)] + body + [Span(role: rest, range: end..<total)]
    }
}

/// The same 12-byte body sent in the three ways, and what the client concludes when the connection drops.
public enum ResponseTape: CaseIterable, Sendable {
    case contentLength, chunked, untilClose

    public static let body = "hello, world"

    public enum Verdict: Equatable, Sendable {
        case complete
        /// Bytes are missing, and the client knows how many.
        case short(got: Int, of: Int)
        /// The zero chunk is missing; how many bytes, the client doesn't know.
        case unfinished
        /// The client takes as complete a response that didn't arrive whole.
        case deceived(got: Int)
    }

    public var fields: String {
        switch self {
        case .contentLength: "Content-Length: 12"
        case .chunked: "Transfer-Encoding: chunked"
        case .untilClose: "Connection: close"
        }
    }

    /// The bytes after the empty line, in spans: the body's and those that only mark size.
    public var parts: [(bytes: String, isBody: Bool)] {
        switch self {
        case .contentLength, .untilClose: [(Self.body, true)]
        case .chunked: [("5\r\n", false), ("hello", true), ("\r\n7\r\n", false), (", world", true), ("\r\n0\r\n\r\n", false)]
        }
    }

    public var wire: String { parts.map(\.bytes).joined() }

    /// How many bytes of the wire had arrived when the body was at `got` bytes; with `whole`, all of them.
    public func arrived(got: Int, whole: Bool) -> Int {
        if whole { return wire.utf8.count }
        var wire = 0, body = 0
        for part in parts {
            let count = part.bytes.utf8.count
            if part.isBody {
                if body + count >= got { return wire + got - body }
                body += count
            } else if body == got {
                return wire
            }
            wire += count
        }
        return wire
    }

    public func verdict(got: Int, whole: Bool) -> Verdict {
        if whole { return .complete }
        switch self {
        case .contentLength: return got == Self.body.utf8.count ? .complete : .short(got: got, of: Self.body.utf8.count)
        case .chunked: return .unfinished
        case .untilClose: return got == Self.body.utf8.count ? .complete : .deceived(got: got)
        }
    }
}

/// What a chunked body puts on the wire for each piece the application writes.
public struct ChunkTape: Equatable, Sendable {
    public struct Chunk: Equatable, Identifiable, Sendable {
        public let id: Int
        public let size: Int
        /// The client had already stopped reading: a zero-size chunk came before.
        public let orphan: Bool

        public var hex: String { String(size, radix: 16) }
        /// Size, CRLF, data and CRLF.
        public var wire: Int { hex.utf8.count + 2 + size + 2 }
    }

    public let chunks: [Chunk]
    public let ended: Bool

    /// - ended: the application called `end()`, which writes the zero chunk and the empty line.
    public init(_ sizes: [Int], ended: Bool) {
        let zero = sizes.firstIndex(of: 0)
        chunks = sizes.enumerated().map { i, size in Chunk(id: i, size: size, orphan: zero.map { i > $0 } ?? false) }
        self.ended = ended
    }

    /// How many body bytes the client received, and whether it already took the response as complete.
    public var received: Int { chunks.filter { !$0.orphan }.reduce(0) { $0 + $1.size } }
    public var clientDone: Bool { ended || chunks.contains { $0.size == 0 } }
    public var wire: Int { chunks.reduce(0) { $0 + $1.wire } + (ended ? 5 : 0) }
}

/// Two small requests on the same stream, cut at one point: what leaves the buffer on each chunk.
public enum PersistentFeed {
    public static let requests = ["/a", "/b"].map { "GET \($0) HTTP/1.1\r\nHost: web\r\n\r\n" }
    public static let stream = requests.joined()

    /// Where each request ends in the stream.
    public static var ends: [Int] {
        var total = 0
        return requests.map { total += $0.utf8.count; return total }
    }

    public struct Step: Equatable, Sendable {
        public let arrived: Int
        /// How far the buffer has been cut.
        public let consumed: Int
        /// How many requests have been answered.
        public let answered: Int
        /// This step is an arrival; otherwise, it is a request leaving the buffer.
        public let isArrival: Bool
    }

    public static func steps(cut: Int) -> [Step] {
        var steps: [Step] = [], consumed = 0, answered = 0
        for arrived in Set([cut, stream.utf8.count]).sorted() {
            steps.append(Step(arrived: arrived, consumed: consumed, answered: answered, isArrival: true))
            for end in ends where end > consumed && end <= arrived {
                consumed = end
                answered += 1
                steps.append(Step(arrived: arrived, consumed: consumed, answered: answered, isArrival: false))
            }
        }
        return steps
    }
}
