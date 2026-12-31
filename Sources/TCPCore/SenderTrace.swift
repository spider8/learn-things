import Foundation
import LearnCore

/// A connection seen by the sender: the segments that went between the two ends, with each one's
/// fate, and what the sender knew at each step. It is one more reading of the log: the sequence
/// diagram, the time × sequence chart and the sender's window come from here.
public struct SenderTrace: Hashable, Sendable {
    /// An end-to-end TCP segment. Each hop on the path is a different frame in the log; here they
    /// become a single message, from leaving one end to arriving at the other.
    public struct Message: Hashable, Sendable, Identifiable {
        public enum Fate: Hashable, Sendable {
            case arrived
            case lost
            /// The run ended before it arrived.
            case unknown
        }

        /// The frame that left the origin end.
        public let id: Int
        /// From the sender to the receiver (data), or the reverse (acks).
        public let outbound: Bool
        public let sentStep: Int
        public let sentAt: Int
        public let fate: Fate
        /// Step and time of the arrival or loss; the end of the run when the fate is uncertain.
        public let endStep: Int
        public let endAt: Int
        public let tcp: TCPHeader
        /// The same sequence range had already left before.
        public let retransmit: Bool

        /// Sequence numbers the segment takes: the data, plus 1 for SYN and for FIN.
        public var length: Int {
            tcp.len + (tcp.flags.contains("SYN") ? 1 : 0) + (tcp.flags.contains("FIN") ? 1 : 0)
        }

        public var seq: Int { tcp.relSeq ?? 0 }
    }

    /// What the sender knew after a step.
    public struct Moment: Hashable, Sendable {
        /// Everything up to here has been acknowledged (relative sequence number).
        public let acked: Int
        /// The next sequence number to leave.
        public let next: Int
        /// The last window advertised by the receiver; nil before hearing from the other side.
        public let window: Int?
        public let retransmissions: Int
        public let timer: RetransmissionTimer?
        /// Stored segments, with no ack covering them, in stream order.
        public let outstanding: [Message]
        /// Sequence numbers the sender has sent that aren't on the wire yet: the segment waits at
        /// the interface for the ARP reply, or leaves in one of the next steps.
        public let unsent: Int
    }

    public let sender: String
    public let receiver: String
    public let messages: [Message]
    /// Sequence numbers of the whole stream: SYN, the bytes and FIN.
    public let span: Int
    /// The last instant with anything from this connection.
    public let lastAt: Int

    private let simulation: Simulation
    private let local: Endpoint
    private let remote: Endpoint

    struct Endpoint: Hashable, Sendable {
        let ip: String
        let port: Int

        init?(_ text: String) {
            guard let colon = text.lastIndex(of: ":"), let port = Int(text[text.index(after: colon)...]) else { return nil }
            ip = String(text[..<colon])
            self.port = port
        }
    }

    /// The connections you can follow: the client side of each of the scenario's flows.
    public static func clients(in simulation: Simulation) -> [String] {
        var seen: [String] = []
        for flow in simulation.flows where !seen.contains(flow.client) { seen.append(flow.client) }
        return seen
    }

    public init?(_ simulation: Simulation, client: String) {
        guard let flow = simulation.flows.first(where: { $0.client == client }),
              let conn = simulation.states.lazy.flatMap(\.conns).first(where: { $0.node == client && $0.role == "client" }),
              let local = Endpoint(conn.local),
              let remote = Endpoint(conn.remote)
        else { return nil }

        self.simulation = simulation
        self.local = local
        self.remote = remote
        sender = client
        receiver = flow.server
        span = flow.bytes + 2

        let receiverNode = simulation.topology.nodes.first { $0.ifaces.contains { $0.ip == remote.ip } }?.name
        messages = Self.messages(in: simulation, sender: client, receiver: receiverNode, local: local, remote: remote)
        lastAt = messages.map { max($0.sentAt, $0.fate == .unknown ? $0.sentAt : $0.endAt) }.max() ?? 0
    }

    /// Joins each segment's hops: the frame that leaves one end and the one that arrives at the
    /// other (or gets lost on the way) have the same TCP header, and the path delivers in order.
    private static func messages(
        in sim: Simulation, sender: String, receiver: String?, local: Endpoint, remote: Endpoint
    ) -> [Message] {
        struct Key: Hashable {
            let outbound: Bool
            let seq: UInt32
            let ack: UInt32?
            let flags: [String]
            let len: Int
        }

        func key(_ frame: Frame) -> Key? {
            guard let ip = frame.ip, let tcp = frame.tcp else { return nil }
            if ip.src == local.ip, ip.dst == remote.ip, tcp.srcPort == local.port, tcp.dstPort == remote.port {
                return Key(outbound: true, seq: tcp.seq, ack: tcp.ack, flags: tcp.flags, len: tcp.len)
            }
            if ip.src == remote.ip, ip.dst == local.ip, tcp.srcPort == remote.port, tcp.dstPort == local.port {
                return Key(outbound: false, seq: tcp.seq, ack: tcp.ack, flags: tcp.flags, len: tcp.len)
            }
            return nil
        }

        struct Pending {
            let frame: Int
            let step: Int
            let at: Int
            var end: (Message.Fate, Int, Int)?
        }

        var order: [Pending] = []
        var waiting: [Key: [Int]] = [:]
        let lastStep = max(0, sim.events.count - 1)

        for (step, event) in sim.events.enumerated() {
            guard let id = event.frame, sim.frames.indices.contains(id), let k = key(sim.frames[id]) else { continue }
            let origin = k.outbound ? sender : receiver
            let target = k.outbound ? receiver : sender
            switch event.kind {
            case .send where event.node == origin:
                waiting[k, default: []].append(order.count)
                order.append(Pending(frame: id, step: step, at: event.t))
            case .arrive where event.node == target && event.ignored != true:
                if let i = waiting[k]?.first {
                    waiting[k]?.removeFirst()
                    order[i].end = (.arrived, step, event.t)
                }
            case .drop:
                if let i = waiting[k]?.first {
                    waiting[k]?.removeFirst()
                    order[i].end = (.lost, step, event.t)
                }
            default:
                break
            }
        }

        var sentBefore: [Bool: Set<Int>] = [:]
        return order.map { p in
            let tcp = sim.frames[p.frame].tcp!
            let outbound = key(sim.frames[p.frame])!.outbound
            let (fate, endStep, endAt) = p.end ?? (.unknown, lastStep, sim.endedAt)
            let occupies = tcp.len > 0 || tcp.flags.contains("SYN") || tcp.flags.contains("FIN")
            let seq = tcp.relSeq ?? 0
            let again = occupies && sentBefore[outbound, default: []].contains(seq)
            if occupies { sentBefore[outbound, default: []].insert(seq) }
            return Message(
                id: p.frame, outbound: outbound, sentStep: p.step, sentAt: p.at,
                fate: fate, endStep: endStep, endAt: endAt, tcp: tcp, retransmit: again || tcp.retransmit
            )
        }
    }

    /// The sender after step `step`.
    public func moment(atStep step: Int) -> Moment {
        let sent = messages.filter { $0.outbound && $0.sentStep <= step }
        let heard = messages.filter { !$0.outbound && $0.fate == .arrived && $0.endStep <= step }
        let acked = heard.compactMap(\.tcp.relAck).max() ?? 0
        let window = heard.last?.tcp.window

        let conn = state(atStep: step)
        let onWire = sent.map { $0.seq + $0.length }.max() ?? 0
        let next = max(onWire, acked + (conn?.sender.inFlight ?? 0))

        // The last send of each still-unacked range is the one stored.
        var latest: [Int: Message] = [:]
        for m in sent where m.length > 0 && m.seq + m.length > acked { latest[m.seq] = m }
        let outstanding = latest.values.sorted { $0.seq < $1.seq }

        return Moment(
            acked: acked,
            next: next,
            window: window,
            retransmissions: conn?.sender.retransmissions ?? 0,
            timer: conn?.sender.timer,
            outstanding: outstanding,
            unsent: next - onWire
        )
    }

    /// The state of the sender's connection in the log, after the step.
    public func state(atStep step: Int) -> ConnectionState? {
        guard simulation.events.indices.contains(step) else { return nil }
        return simulation.connections(after: simulation.events[step]).first { $0.node == sender && $0.role == "client" }
    }
}
