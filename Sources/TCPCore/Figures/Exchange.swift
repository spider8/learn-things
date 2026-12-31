import Foundation

/// The conversation the window and loss figures reproduce: the course's sender and receiver, on the
/// same millisecond in which the reference pieces act, plus what a real TCP adds by choice (fast
/// retransmit, SACK, window update). `ExchangeTests` checks it against `TCPSender`, `TCPReceiver`
/// and the pocket network. The numbers are relative: the first byte is 1.
package struct Exchange: Hashable, Sendable {
    package enum Recovery: Hashable, Sendable, CaseIterable {
        /// Only the RTO, as in the course's `TCPSender`.
        case timeout
        /// Three duplicate acks retransmit right away (NewReno, RFC 6582).
        case duplicates
        /// The receiver lists the blocks it already has (RFC 2018 and RFC 6675).
        case sack
    }

    package enum Reader: Hashable, Sendable {
        /// The application reads before the ack leaves: the advertised window doesn't change.
        case instant
        case slow(chunk: Int, every: Int)
    }

    package struct Setup: Hashable, Sendable {
        package var bytes = 7000
        /// The application writes a segment every `pace` ms; 0 writes everything at once.
        package var pace = 2
        /// One way only, in ms.
        package var delay = 21
        package var rto = 1000
        package var capacity = 64_000
        package var reader = Reader.instant
        package var recovery = Recovery.timeout
        /// The receiver sends an ack when a read opens a window that was at zero.
        package var announces = false
        /// A zero window counts as 1 for the sender.
        package var probes = true
        package var fin = false
        /// The instant the SYN+ACK reaches the sender; `nil` starts at 0 without showing it.
        package var opening: Int?
        /// Segments lost the first time they leave, by the number of the first byte.
        package var lost: Set<Int> = []
        package var lostAcks: Set<Int> = []

        package init() {}
    }

    package struct Packet: Hashable, Sendable, Identifiable {
        package let id: Int
        /// From the sender to the receiver.
        package let outbound: Bool
        package let sent: Int
        package let arrival: Int
        package let lost: Bool
        package var seq = 0
        package var length = 0
        package var fin = false
        package var retransmit = false
        package var probe = false
        package var ack = 1
        package var window = 0
        package var opening = false
        /// An ack that acknowledges nothing new.
        package var repeated = false
        /// The receiver announces on its own that the window has opened.
        package var update = false

        package var last: Int { seq + length - 1 }
    }

    package enum Happening: Hashable, Sendable {
        case departs(Int)
        case arrives(Int)
        case reads(Int)
    }

    /// What each side knows after an event.
    package struct Moment: Hashable, Sendable {
        package let time: Int
        package let happening: Happening
        /// Everything before this number has been acknowledged.
        package let acked: Int
        package let next: Int
        package let window: Int
        /// The segments on the sender's list, from oldest to newest.
        package let outstanding: [ClosedRange<Int>]
        package let repeats: Int
        package let retransmissions: Int
        /// When the timer expires, if it is running.
        package let deadline: Int?
        package let rto: Int
        /// Bytes that have entered the incoming queue, and how many the application has read.
        package let pushed: Int
        package let popped: Int
        /// What the receiver holds after a gap.
        package let pending: [ClosedRange<Int>]
    }

    package let setup: Setup
    package let packets: [Packet]
    package let moments: [Moment]
    /// The conversation stopped without delivering everything, and nothing else will happen.
    package let stuck: Bool

    package init(_ setup: Setup) {
        var machine = Machine(setup)
        machine.run()
        self.setup = setup
        packets = machine.packets
        moments = machine.moments
        stuck = machine.stuck
    }

    /// When the last ack reaches the sender.
    package var end: Int {
        moments.last { if case .arrives(let id) = $0.happening { !packets[id].outbound } else { false } }?.time ?? 0
    }

    /// The longest stretch in which nothing moves on the wire, between the last arrival and the
    /// next departure.
    package var silence: ClosedRange<Int>? {
        var last: Int?, best: ClosedRange<Int>?
        for moment in moments {
            if case .reads = moment.happening { continue }
            if let last, moment.time - last > best.map({ $0.upperBound - $0.lowerBound }) ?? setup.delay { best = last...moment.time }
            last = moment.time
        }
        return best
    }

    package static let segment = 1000

    /// A figure's steps: the index of the last moment of each one. Consecutive sends move together,
    /// and so does what happens on web; each ack that reaches the sender is a step, with what it
    /// causes to leave.
    /// - splitting: each arrival at web is a step. - pausing: the first send, and what an ack
    ///   releases, are too.
    package func beats(splitting: Bool = false, pausing: Bool = false) -> [Int] {
        var beats: [Int] = []
        for (index, moment) in moments.enumerated() {
            let freed = index == 1 || (atSender(moment) && index > 0 && isAck(moments[index - 1]))
            if index > 0, !(pausing && freed), joins(moments[index - 1], moment, splitting) { beats[beats.count - 1] = index } else { beats.append(index) }
        }
        return beats
    }

    private func joins(_ before: Moment, _ moment: Moment, _ splitting: Bool) -> Bool {
        let near = moment.time - before.time <= max(setup.pace, 1) * 2
        switch moment.happening {
        case .reads: return false
        case .arrives(let id):
            guard packets[id].outbound, !splitting, near, case .departs(let other) = before.happening else { return false }
            return !packets[other].outbound
        case .departs(let id) where packets[id].outbound:
            // What the timer sends is a step of its own.
            if packets[id].retransmit, moment.time != before.time { return false }
            return near && atSender(before)
        case .departs: return moment.time == before.time && !atSender(before)
        }
    }

    private func isAck(_ moment: Moment) -> Bool {
        if case .arrives(let id) = moment.happening { !packets[id].outbound } else { false }
    }

    private func atSender(_ moment: Moment) -> Bool {
        switch moment.happening {
        case .departs(let id): packets[id].outbound
        case .arrives(let id): !packets[id].outbound
        case .reads: false
        }
    }
}

/// The receiving end: the course's `Reassembler` and `TCPReceiver`, in ranges instead of bytes.
package struct ReceivingEnd: Hashable, Sendable {
    package let capacity: Int
    package private(set) var pushed = 0
    package private(set) var popped = 0
    /// What arrived after a gap, in sequence numbers.
    package private(set) var pending: [ClosedRange<Int>] = []
    private var finAt: Int?

    package init(capacity: Int) { self.capacity = capacity }

    package var unread: Int { pushed - popped }
    package var closed: Bool { finAt == pushed + 1 }
    package var ack: Int { pushed + 1 + (closed ? 1 : 0) }
    package var window: Int { min(capacity - unread, 65_535) }
    /// The last number that still fits.
    package var limit: Int { popped + capacity }

    package mutating func absorb(_ seq: Int, length: Int, fin: Bool = false) {
        let first = max(seq, pushed + 1), last = min(seq + length - 1, limit)
        if fin { finAt = seq + length }
        if first <= last { insert(first...last) }
        if let front = pending.first, front.lowerBound == pushed + 1 {
            pushed = front.upperBound
            pending.removeFirst()
        }
    }

    package mutating func read(upTo count: Int) -> Int {
        let taken = min(count, unread)
        popped += taken
        return taken
    }

    private mutating func insert(_ range: ClosedRange<Int>) {
        var merged = range
        pending.removeAll { other in
            guard other.lowerBound <= merged.upperBound + 1, merged.lowerBound <= other.upperBound + 1 else { return false }
            merged = min(other.lowerBound, merged.lowerBound)...max(other.upperBound, merged.upperBound)
            return true
        }
        pending.append(merged)
        pending.sort { $0.lowerBound < $1.lowerBound }
    }
}

private struct Machine {
    typealias Packet = Exchange.Packet
    typealias Segment = (seq: Int, length: Int, fin: Bool)

    let setup: Exchange.Setup
    var packets: [Packet] = []
    var moments: [Exchange.Moment] = []
    var stuck = false

    private var now = 0
    private var flying: [(at: Int, id: Int)] = []

    // The sender.
    private var written = 0
    private var next = 1
    private var acked = 1
    private var window: Int
    private var finSent = false
    private var outstanding: [Segment] = []
    private var rto: Int
    private var running = false
    private var elapsed = 0
    private var retransmissions = 0
    private var repeats = 0
    /// How far what was in flight went when fast recovery began.
    private var recovering: Int?
    private var repaired: Set<Int> = []

    // The receiver.
    private var receiver: ReceivingEnd
    private var lastRead = Int.min / 2
    private var lastAck = 1
    /// The blocks each ack would list with SACK.
    private var blocks: [Int: [ClosedRange<Int>]] = [:]

    init(_ setup: Exchange.Setup) {
        self.setup = setup
        window = setup.capacity
        rto = setup.rto
        receiver = ReceivingEnd(capacity: setup.capacity)
    }

    private var start: Int { setup.opening ?? 0 }

    mutating func run() {
        now = start
        if let opening = setup.opening {
            now = opening - setup.delay
            depart(Packet(id: 0, outbound: false, sent: now, arrival: opening, lost: false, window: setup.capacity, opening: true))
            now = opening
        }
        while now < 60_000 {
            if now > start { tick() }
            while let first = flying.first, first.at <= now {
                flying.removeFirst()
                arrive(packets[first.id])
            }
            write()
            push()
            read()
            if written == setup.bytes, flying.isEmpty, !running, receiver.unread == 0 {
                stuck = receiver.popped < setup.bytes
                return
            }
            now += 1
        }
    }

    // MARK: The sender

    private mutating func write() {
        guard written < setup.bytes else { return }
        guard setup.pace > 0 else { written = setup.bytes; return }
        if (now - start) % setup.pace == 0 { written = min(written + Exchange.segment, setup.bytes) }
    }

    private mutating func push() {
        let edge = acked + (setup.probes ? max(window, 1) : window)
        while next < edge, !finSent {
            let room = edge - next
            let length = min(Exchange.segment, room, written - (next - 1))
            let fin = setup.fin && written == setup.bytes && next - 1 + length == written && room > length
            guard length > 0 || fin else { return }
            let segment = (next, length, fin)
            finSent = fin
            outstanding.append(segment)
            next += length + (fin ? 1 : 0)
            if !running { running = true; elapsed = 0 }
            transmit(segment, retransmit: false)
        }
    }

    private mutating func transmit(_ segment: Segment, retransmit: Bool) {
        depart(Packet(id: packets.count, outbound: true, sent: now, arrival: now + setup.delay,
                      lost: !retransmit && setup.lost.contains(segment.seq),
                      seq: segment.seq, length: segment.length, fin: segment.fin, retransmit: retransmit, probe: window == 0))
    }

    private mutating func tick() {
        guard running else { return }
        elapsed += 1
        guard elapsed >= rto, let first = outstanding.first else { return }
        if window > 0 {
            retransmissions += 1
            rto *= 2
        }
        elapsed = 0
        // The RTO undoes fast recovery: what's missing goes out through the timer.
        recovering = nil
        repeats = 0
        transmit(first, retransmit: true)
    }

    /// Reads the ack and says what it makes retransmit right away.
    private mutating func acknowledge(_ packet: Packet) -> [Segment] {
        window = packet.window
        let fast = setup.recovery != .timeout, held = blocks[packet.id] ?? []
        guard packet.ack > acked else {
            guard packet.repeated else { return [] }
            repeats += 1
            guard fast else { return [] }
            if repeats == 3, recovering == nil {
                recovering = next
                repaired = []
                return front()
            }
            return setup.recovery == .sack && recovering != nil ? holes(under: held) : []
        }
        acked = packet.ack
        repeats = 0
        let before = outstanding.count
        outstanding.removeAll { $0.seq + $0.length + ($0.fin ? 1 : 0) <= packet.ack }
        if outstanding.count < before {
            rto = setup.rto
            retransmissions = 0
            elapsed = 0
            running = !outstanding.isEmpty
        }
        guard let point = recovering else { return [] }
        if acked >= point {
            recovering = nil
            return []
        }
        return setup.recovery == .duplicates ? front() : holes(under: held)
    }

    private mutating func front() -> [Segment] {
        guard let first = outstanding.first, repaired.insert(first.seq).inserted else { return [] }
        return [first]
    }

    /// RFC 6675: a segment is deemed lost when more than two full segments' worth has arrived above it.
    private mutating func holes(under held: [ClosedRange<Int>]) -> [Segment] {
        outstanding.filter { segment in
            guard !repaired.contains(segment.seq), !held.contains(where: { $0.contains(segment.seq) }) else { return false }
            let above = held.reduce(0) { $0 + ($1.lowerBound > segment.seq ? $1.count : 0) }
            guard above > 2 * Exchange.segment else { return false }
            repaired.insert(segment.seq)
            return true
        }
    }

    // MARK: The receiver

    private mutating func reply(update: Bool = false) {
        let ack = receiver.ack, id = packets.count
        blocks[id] = receiver.pending
        depart(Packet(id: id, outbound: false, sent: now, arrival: now + setup.delay, lost: setup.lostAcks.contains(ack),
                      ack: ack, window: receiver.window, repeated: ack == lastAck, update: update))
        lastAck = ack
    }

    private mutating func read() {
        guard case .slow(let chunk, let every) = setup.reader, receiver.unread > 0, now - lastRead >= every else { return }
        let shut = receiver.window == 0
        lastRead = now
        let count = receiver.read(upTo: chunk)
        note(.reads(count))
        if shut, setup.announces { reply(update: true) }
    }

    // MARK: The log

    private mutating func depart(_ packet: Packet) {
        packets.append(packet)
        if !packet.lost { flying.append((packet.arrival, packet.id)) }
        note(.departs(packet.id))
    }

    private mutating func arrive(_ packet: Packet) {
        if packet.outbound {
            receiver.absorb(packet.seq, length: packet.length, fin: packet.fin)
            if setup.reader == .instant { _ = receiver.read(upTo: .max) }
            note(.arrives(packet.id))
            reply()
        } else {
            let resend = packet.opening ? [] : acknowledge(packet)
            note(.arrives(packet.id))
            for segment in resend { transmit(segment, retransmit: true) }
            push()
        }
    }

    private mutating func note(_ happening: Exchange.Happening) {
        moments.append(.init(
            time: now, happening: happening, acked: acked, next: next, window: window,
            outstanding: outstanding.map { $0.seq...max($0.seq, $0.seq + $0.length - 1) },
            repeats: repeats, retransmissions: retransmissions, deadline: running ? now + rto - elapsed : nil, rto: rto,
            pushed: receiver.pushed, popped: receiver.popped, pending: receiver.pending
        ))
    }
}

extension Exchange.Setup {
    /// The Janela cheia scenario: web's queue holds 2,000 bytes, and the application reads 500 every 250 ms.
    package static var fullWindow: Self {
        var setup = Self()
        setup.bytes = 6000
        setup.pace = 0
        setup.capacity = 2000
        setup.reader = .slow(chunk: 500, every: 250)
        setup.fin = true
        setup.opening = 84
        return setup
    }
}
