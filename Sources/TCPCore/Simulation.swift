import Foundation
import LearnCore

/// The log of one run of the pocket network, as `net.ts` produces it.
///
/// It is the interface's single source: the network screen, the sequence diagram and the time ×
/// sequence chart are readings of this log.
public struct Simulation: Decodable, Hashable, Sendable {
    public enum Status: String, Decodable, Sendable {
        /// All flows arrived intact and the connections closed.
        case ok
        /// The scenario's time ran out before that.
        case incomplete
        /// A piece threw an exception or broke the contract.
        case crash
    }

    public let scenario: String
    public let status: Status
    /// Millisecond of the virtual clock at which the run stopped.
    public let endedAt: Int
    public let events: [NetEvent]
    /// Each frame put on the wire; `NetEvent.frame` is the index here.
    public let frames: [Frame]
    /// The state of the connections, stored only when it changes; `NetEvent.state` points here.
    public let states: [StateSnapshot]
    public let flows: [FlowSummary]
    public let crash: Crash?
    /// What the learner's code wrote with `console.log`.
    public let logs: [String]
    public let topology: Topology

    /// The state of the connections after the step that produced the event.
    public func connections(after event: NetEvent) -> [ConnectionState] {
        states.indices.contains(event.state) ? states[event.state].conns : []
    }

    /// How many times a sender repeated a segment. The router puts the same segment in a new frame
    /// on each link, and the repeat mark goes along: only the frame that left whoever wrote the
    /// datagram counts.
    public var retransmissions: Int {
        frames.count { frame in
            frame.tcp?.retransmit == true && topology.owner(ofMAC: frame.src)?.ifaces.contains { $0.ip == frame.ip?.src } == true
        }
    }
}

/// The network that ran: nodes, interfaces, links and the router's table.
public struct Topology: Decodable, Hashable, Sendable {
    public struct Node: Decodable, Hashable, Sendable {
        public let name: String
        /// "host" or "router".
        public let kind: String
        public let ifaces: [Interface]
    }

    public struct Interface: Decodable, Hashable, Sendable {
        public let name: String
        public let ip: String
        public let mac: String
        public let link: String
    }

    public struct Link: Decodable, Hashable, Sendable {
        public let name: String
        /// Delay from one end to the other, in ms.
        public let latency: Int
    }

    public struct Route: Decodable, Hashable, Sendable {
        public let prefix: String
        public let length: Int
        public let nextHop: String?
        public let iface: Int
    }

    public let nodes: [Node]
    public let links: [Link]
    public let routes: [Route]

    public func node(_ name: String) -> Node? {
        nodes.first { $0.name == name }
    }

    /// Interface number `index` of a node, in the order the engine created them.
    public func iface(_ index: Int, of node: String) -> Interface? {
        guard let ifaces = self.node(node)?.ifaces, ifaces.indices.contains(index) else { return nil }
        return ifaces[index]
    }

    /// Who has this Ethernet address.
    public func owner(ofMAC mac: String) -> Node? {
        nodes.first { $0.ifaces.contains { $0.mac == mac } }
    }

    /// The nodes attached to a link.
    public func nodes(on link: String) -> [Node] {
        nodes.filter { $0.ifaces.contains { $0.link == link } }
    }
}

public struct NetEvent: Decodable, Hashable, Sendable {
    public enum Kind: String, Decodable, Sendable {
        /// An application opened, wrote, read or closed.
        case app
        /// A frame left an interface.
        case send
        /// A frame reached an interface (`ignored` when it wasn't meant for it).
        case arrive
        /// A frame got lost on the link.
        case drop
        /// The run stopped on an exception; the details are in `Simulation.crash`.
        case crash
    }

    public let t: Int
    public let kind: Kind
    /// Index into `Simulation.states`; −1 before any connection exists.
    public let state: Int
    public let node: String?
    public let iface: Int?
    public let link: String?
    public let frame: Int?
    public let text: String?
    public let reason: String?
    public let ignored: Bool?
    /// On the router: the route the table says to use, to compare with what the piece did.
    public let expectedRoute: ExpectedRoute?
}

public struct ExpectedRoute: Decodable, Hashable, Sendable {
    public let route: String?
    public let iface: Int?
    public let nextHop: String?
    /// "no route" or "TTL expired" when the right thing is to drop.
    public let drop: String?
}

public struct Frame: Decodable, Hashable, Sendable {
    public let id: Int
    public let src: String
    public let dst: String
    /// "ipv4" or "arp".
    public let type: String
    public let arp: ARPHeader?
    public let ip: IPHeader?
    public let tcp: TCPHeader?
}

public struct ARPHeader: Decodable, Hashable, Sendable {
    public let op: String
    public let senderMac: String
    public let senderIp: String
    public let targetMac: String
    public let targetIp: String
}

public struct IPHeader: Decodable, Hashable, Sendable {
    public let src: String
    public let dst: String
    public let ttl: Int
}

public struct TCPHeader: Decodable, Hashable, Sendable {
    public enum Kind: String, Decodable, Sendable {
        case syn, synack, data, ack, fin, rst
    }

    public let srcPort: Int
    public let dstPort: Int
    public let seq: UInt32
    public let ack: UInt32?
    public let window: Int
    public let flags: [String]
    public let kind: Kind
    /// Data bytes, not counting SYN and FIN.
    public let len: Int
    public let preview: String
    /// Sequence number relative to the sender's ISN (the SYN is 0).
    public let relSeq: Int?
    public let relAck: Int?
    public let retransmit: Bool
}

public struct StateSnapshot: Decodable, Hashable, Sendable {
    public let t: Int
    public let conns: [ConnectionState]
}

public struct ConnectionState: Decodable, Hashable, Sendable {
    public let node: String
    /// "client" or "server".
    public let role: String
    public let local: String
    public let remote: String
    /// LISTEN, SYN_SENT, ESTABLISHED, FIN_WAIT, CLOSED and the like, deduced from what went over the wire.
    public let state: String
    public let sender: SenderState
    public let receiver: ReceiverState
}

public struct SenderState: Decodable, Hashable, Sendable {
    public let inFlight: Int
    public let retransmissions: Int
    public let buffered: Int
    /// Only when the sender has `inspect()`, like the reference one.
    public let timer: RetransmissionTimer?
}

public struct RetransmissionTimer: Decodable, Hashable, Sendable {
    public let rto: Double
    /// Millisecond at which the timer expires; nil when it is stopped.
    public let deadline: Double?

    /// How long until it expires at instant `clock`; nil with the timer stopped.
    public func remaining(at clock: Int) -> Int? {
        deadline.map { max(0, Int($0) - clock) }
    }
}

public struct ReceiverState: Decodable, Hashable, Sendable {
    /// Relative to the other side's ISN; nil before the SYN.
    public let ackno: Int?
    public let window: Int
    public let pending: Int
    public let pushed: Int
    public let popped: Int
}

public struct FlowSummary: Decodable, Hashable, Sendable {
    public let client: String
    public let server: String
    public let dst: String
    public let bytes: Int
    public let delivered: Int
    public let intact: Bool
    public let closed: Bool
    public let aborted: Bool
    /// The scenario expects this flow not to complete (unreachable destination).
    public let expectFailure: Bool
    /// Only in HTTP scenarios: the bytes of the request and the response.
    public let http: HTTPExchange?
}

/// An HTTP conversation on the pocket network. Each character is a byte, as on the wire.
public struct HTTPExchange: Decodable, Hashable, Sendable {
    /// What ana sent.
    public let request: String
    /// What reached ana through the TCP stack.
    public let response: String
    /// What web's HTTPConnection wrote; equal to `response` when the stack delivered everything.
    public let served: String
}

public struct Crash: Decodable, Hashable, Sendable {
    public struct Location: Decodable, Hashable, Sendable {
        public let function: String?
        /// Name of the learner's file, without `.ts`.
        public let file: String
        public let line: Int
        public let column: Int
    }

    public let name: String
    public let message: String
    /// The piece that broke the contract, when that was it.
    public let piece: String?
    /// Where in the learner's code; nil when the exception came from outside it.
    public let at: Location?
}
