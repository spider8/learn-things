import Foundation

// The timing computations of the HTTP figures: who waits for whom, in ms or in frames.

/// The same resources requested in four ways. One row per resource, like a browser's network panel:
/// how long it waited its turn, the handshake, the round trip and, if the response was ready before
/// it could leave, how long it was held.
public struct ConnectionPlan: Equatable, Sendable {
    public enum Mode: CaseIterable, Sendable { case closes, keeps, pipelines, six }
    public enum Phase: Equatable, Sendable { case handshake, exchange, thinking, blocked }

    public struct Span: Equatable, Sendable {
        public let phase: Phase
        public let start: Int
        public let end: Int
    }

    public struct Row: Equatable, Identifiable, Sendable {
        public let id: Int
        public let connection: Int
        public let spans: [Span]
        public var end: Int { spans.last?.end ?? 0 }
    }

    public let rows: [Row]
    public let connections: Int
    public var total: Int { rows.map(\.end).max() ?? 0 }

    /// - slow: how long the server takes to build the first response; the others leave right away.
    public init(_ mode: Mode, count: Int, rtt: Int, slow: Int = 0) {
        func work(_ resource: Int) -> Int { resource == 0 ? slow : 0 }
        func exchange(_ resource: Int, at start: Int) -> [Span] {
            let sent = Span(phase: .exchange, start: start, end: start + rtt)
            return work(resource) == 0 ? [sent] : [sent, Span(phase: .thinking, start: sent.end, end: sent.end + work(resource))]
        }
        var rows: [Row] = []
        switch mode {
        case .closes:
            var now = 0
            for i in 0..<count {
                let spans = [Span(phase: .handshake, start: now, end: now + rtt)] + exchange(i, at: now + rtt)
                now = spans.last!.end
                rows.append(Row(id: i, connection: i, spans: spans))
            }
        case .keeps, .six:
            // Each new connection pays the handshake; the next resource goes to whichever is free first.
            var free = Array(repeating: 0, count: mode == .six ? min(6, count) : 1)
            var opened = Set<Int>()
            for i in 0..<count {
                let c = free.indices.min { (free[$0], $0) < (free[$1], $1) }!
                let hello = opened.insert(c).inserted ? [Span(phase: .handshake, start: free[c], end: free[c] + rtt)] : []
                let spans = hello + exchange(i, at: hello.last?.end ?? free[c])
                free[c] = spans.last!.end
                rows.append(Row(id: i, connection: c, spans: spans))
            }
        case .pipelines:
            // All requests leave together; responses come back in order, and the one behind waits
            // for the one in front.
            var last = 0
            for i in 0..<count {
                var spans = i == 0 ? [Span(phase: .handshake, start: 0, end: rtt)] : []
                spans += exchange(i, at: rtt)
                let ready = spans.last!.end
                if ready < last { spans.append(Span(phase: .blocked, start: ready, end: last)) }
                last = max(last, ready)
                rows.append(Row(id: i, connection: 0, spans: spans))
            }
        }
        self.rows = rows
        connections = Set(rows.map(\.connection)).count
    }
}

/// One frame (or, in HTTP/1.1, the same number of bytes) of one of the three responses.
public struct StreamFrame: Hashable, Sendable {
    /// The stream number: those opened by the client are odd.
    public let stream: Int
    /// Its position within the response, counting from 0.
    public let index: Int
    public let isLast: Bool

    public init(stream: Int, index: Int, isLast: Bool) {
        self.stream = stream
        self.index = index
        self.isLast = isLast
    }
}

/// Three responses on a single wire: html (stream 1, 3 frames), css (3, 2) and image (5, 4).
public enum FrameSchedule {
    public static let streams: [(id: Int, frames: Int)] = [(1, 3), (3, 2), (5, 4)]

    static func frame(_ stream: Int, _ index: Int) -> StreamFrame {
        StreamFrame(stream: stream, index: index, isLast: index == streams.first { $0.id == stream }!.frames - 1)
    }

    /// HTTP/1.1: responses leave whole, in request order. Nil is the idle wire.
    /// - delay: at which instant the html is ready.
    public static func inOrder(delay: Int) -> [StreamFrame?] {
        Array(repeating: nil, count: delay) + streams.flatMap { stream in (0..<stream.frames).map { frame(stream.id, $0) } }
    }

    /// HTTP/2: at each instant one frame leaves from the next stream that has something to send.
    /// - first: an urgent stream, which goes ahead of the others while it has frames.
    public static func interleaved(delay: Int, first: Int? = nil) -> [StreamFrame?] {
        var sent = Dictionary(uniqueKeysWithValues: streams.map { ($0.id, 0) })
        var wire: [StreamFrame?] = [], turn = 0
        while sent.contains(where: { id, count in count < streams.first { $0.id == id }!.frames }) {
            let ready = { (i: Int) in sent[streams[i].id]! < streams[i].frames && (streams[i].id != 1 || wire.count >= delay) }
            let urgent = streams.indices.first { streams[$0].id == first && ready($0) }
            let next = urgent ?? (0..<streams.count).map { (turn + $0) % streams.count }.first(where: ready)
            guard let next else {
                wire.append(nil)
                continue
            }
            let id = streams[next].id
            wire.append(frame(id, sent[id]!))
            sent[id]! += 1
            if urgent == nil { turn = (next + 1) % streams.count }
        }
        return wire
    }

    /// At which instant the stream's last frame finishes leaving.
    public static func finish(_ stream: Int, in wire: [StreamFrame?]) -> Int {
        (wire.lastIndex { $0?.stream == stream } ?? -1) + 1
    }

    /// The 9 bytes that open every HTTP/2 frame (RFC 9113, section 4.1): length, type, flags and stream.
    public static func header(length: Int, endStream: Bool, stream: Int) -> [UInt8] {
        [UInt8(length >> 16 & 0xFF), UInt8(length >> 8 & 0xFF), UInt8(length & 0xFF), 0x00, endStream ? 0x01 : 0x00,
         UInt8(stream >> 24 & 0x7F), UInt8(stream >> 16 & 0xFF), UInt8(stream >> 8 & 0xFF), UInt8(stream & 0xFF)]
    }
}

/// Nine packets with one frame each, one of them lost: what each receiver has delivered.
public struct HeadOfLine: Equatable, Sendable {
    public enum Status: Equatable, Sendable {
        case onTheWay, lost
        /// It arrived, but waits for an earlier one.
        case held
        case delivered
    }

    public static let frames: [StreamFrame] = FrameSchedule.interleaved(delay: 0).compactMap { $0 }
    /// One step per arrival, the start and the retransmission.
    public static let lastStep = frames.count + 1

    public let lost: Int
    /// 0 is before everything; `n` is after packet `n`'s turn; the last one is the arrival of the resend.
    public let step: Int

    public init(lost: Int, step: Int) {
        self.lost = lost
        self.step = step
    }

    public var resent: Bool { step >= Self.lastStep }
    private func arrived(_ i: Int) -> Bool { i == lost ? resent : i < step }

    private func status(_ i: Int, after before: [Int]) -> Status {
        guard arrived(i) else { return i == lost && step > i ? .lost : .onTheWay }
        return before.allSatisfy(arrived) ? .delivered : .held
    }

    /// A single order for everything: the packet waits for all the previous ones.
    public var tcp: [Status] { Self.frames.indices.map { i in status(i, after: Array(0..<i)) } }
    /// One order per stream: the packet waits only for those of its own stream.
    public var quic: [Status] {
        Self.frames.indices.map { i in status(i, after: (0..<i).filter { Self.frames[$0].stream == Self.frames[i].stream }) }
    }
}
