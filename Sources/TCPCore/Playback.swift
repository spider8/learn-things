import Foundation
import LearnCore

/// The simulation seen step by step: each event in the log is a step, and the frames on the wire
/// appear between the step where they left and the step where they arrived or got lost.
public struct Playback: Hashable, Sendable {
    /// A frame on its way to a node. On a shared link, such as the LAN, the same frame becomes one
    /// flight for each node that receives it.
    public struct Flight: Hashable, Sendable, Identifiable {
        public let id: Int
        public let frame: Int
        public let link: String
        public let from: String
        /// nil when there was nobody on the other side.
        public let to: String?
        public let sentStep: Int
        public let endStep: Int
        public let sentAt: Int
        public let endAt: Int
        /// Lost in the middle of the link: the flight ends halfway.
        public let lost: Bool
    }

    public struct Packet: Hashable, Sendable, Identifiable {
        public let flight: Flight
        /// From 0 (leaving) to 1 (arriving). A lost frame stops at 0.5.
        public let progress: Double
        /// This is the step where it got lost.
        public let vanishing: Bool

        public var id: Int { flight.id }
    }

    /// Frames the scene shows in a single place.
    public struct Cluster: Hashable, Sendable, Identifiable {
        public let packets: [Packet]
        /// What they have in common in the label ("DATA"); nil for a lone frame.
        public let kind: String?

        public var id: Int { packets[0].id }
    }

    public let simulation: Simulation
    public let flights: [Flight]

    public init(_ simulation: Simulation) {
        self.simulation = simulation
        var sends: [Int: (step: Int, event: NetEvent)] = [:]
        var flights: [Flight] = []
        let topology = simulation.topology
        for (i, e) in simulation.events.enumerated() {
            guard let frame = e.frame else { continue }
            switch e.kind {
            case .send:
                sends[frame] = (i, e)
            case .arrive, .drop:
                guard let (step, sent) = sends[frame], let from = sent.node, let link = sent.link else { continue }
                let to = e.kind == .arrive
                    ? e.node
                    : topology.nodes(on: link).first { $0.name != from }?.name
                flights.append(Flight(
                    id: flights.count, frame: frame, link: link, from: from, to: to,
                    sentStep: step, endStep: i, sentAt: sent.t, endAt: e.t, lost: e.kind == .drop
                ))
            case .app, .crash:
                continue
            }
        }
        self.flights = flights
    }

    public var stepCount: Int { simulation.events.count }

    public func time(ofStep step: Int) -> Int {
        simulation.events.indices.contains(step) ? simulation.events[step].t : 0
    }

    /// The frames on the wire after the step, at the position that step's clock gives.
    public func packets(atStep step: Int) -> [Packet] {
        let t = Double(time(ofStep: step))
        return flights.compactMap { f in
            guard f.sentStep <= step, step <= f.endStep else { return nil }
            let span = Double(f.endAt - f.sentAt)
            var fraction = span > 0 ? min(max((t - Double(f.sentAt)) / span, 0), 1) : (step == f.endStep ? 1 : 0)
            if f.lost { fraction *= 0.5 }
            return Packet(flight: f, progress: fraction, vanishing: f.lost && step == f.endStep)
        }
    }

    /// A burst in the same direction doesn't fit in the scene frame by frame: more than three of
    /// the same type become a group. The rest stays as is, in the same order.
    public func clusters(_ packets: [Packet]) -> [Cluster] {
        struct Key: Hashable {
            let from: String, to: String?, link: String, kind: String, retransmit: Bool, vanishing: Bool
        }
        func key(_ packet: Packet) -> Key {
            let frame = simulation.frames[packet.flight.frame]
            return Key(from: packet.flight.from, to: packet.flight.to, link: packet.flight.link,
                       kind: frame.label.split(separator: " ").first.map(String.init) ?? frame.label,
                       retransmit: frame.tcp?.retransmit == true, vanishing: packet.vanishing)
        }
        let groups = Dictionary(grouping: packets, by: key)
        return packets.compactMap { packet in
            let key = key(packet)
            guard let group = groups[key], group.count > 3 else { return Cluster(packets: [packet], kind: nil) }
            return group[0] == packet ? Cluster(packets: group, kind: key.kind) : nil
        }
    }
}
