import Foundation

/// The eleven states of a connection, with the names from RFC 9293.
package enum TCPState: String, Hashable, Sendable, CaseIterable {
    case closed = "CLOSED"
    case listen = "LISTEN"
    case synSent = "SYN_SENT"
    case synReceived = "SYN_RCVD"
    case established = "ESTABLISHED"
    case finWait1 = "FIN_WAIT_1"
    case finWait2 = "FIN_WAIT_2"
    case closing = "CLOSING"
    case timeWait = "TIME_WAIT"
    case closeWait = "CLOSE_WAIT"
    case lastAck = "LAST_ACK"

    /// The name the pocket network shows: it merges and leaves out some states.
    package var pocketName: String? {
        switch self {
        case .finWait1, .finWait2: "FIN_WAIT"
        case .closing, .lastAck: "LAST_ACK"
        case .timeWait: nil
        default: rawValue
        }
    }
}

/// The two ends of a connection and the segments between them: Figure 5 of RFC 9293, set in motion.
/// Each direction delivers in the order sent, and nothing is lost.
package struct ConnectionStates: Hashable, Sendable {
    package enum Side: Int, Hashable, Sendable, CaseIterable {
        case ana, web
        package var other: Side { self == .ana ? .web : .ana }
    }

    package struct Segment: Hashable, Sendable, Identifiable {
        package enum Kind: String, Hashable, Sendable { case syn = "SYN", synAck = "SYN+ACK", ack = "ACK", fin = "FIN", finAck = "FIN+ACK", rst = "RST" }
        package let id: Int
        package let from: Side
        package let kind: Kind
        /// This segment's ack covers the receiver's FIN.
        package let coversFIN: Bool
        /// An ack that hasn't left yet: it waits a moment for a ride on the next segment.
        package var held = false
    }

    package enum Action: Hashable, Sendable {
        case connect
        case close(Side)
        case abort(Side)
        /// Delivers the oldest segment coming from this end.
        case deliver(from: Side)
        /// Two maximum segment lifetimes have passed.
        case expire(Side)
    }

    package private(set) var ana = TCPState.closed
    package private(set) var web = TCPState.listen
    package private(set) var wire: [Segment] = []
    private var sent = 0
    /// Who has already sent FIN, so the next ack knows what it covers.
    private var gotFIN: Set<Side> = []

    package init() {}

    package func state(_ side: Side) -> TCPState { side == .ana ? ana : web }

    /// A CLOSED from before connecting isn't the end.
    package var finished: Bool { sent > 0 && wire.isEmpty && ana == .closed && (web == .closed || web == .listen) }

    package var possible: [Action] {
        var actions: [Action] = sent == 0 ? [.connect] : []
        for side in Side.allCases where [.established, .closeWait].contains(state(side)) { actions.append(.close(side)) }
        for side in Side.allCases where wire.contains(where: { $0.from == side }) { actions.append(.deliver(from: side)) }
        for side in Side.allCases where state(side) == .timeWait { actions.append(.expire(side)) }
        for side in Side.allCases where [.synSent, .synReceived, .established, .finWait1, .finWait2, .closeWait].contains(state(side)) {
            actions.append(.abort(side))
        }
        return actions
    }

    package mutating func perform(_ action: Action) {
        guard possible.contains(action) else { return }
        switch action {
        case .connect:
            move(.ana, to: .synSent)
            send(.ana, .syn)
        case .close(let side):
            move(side, to: state(side) == .established ? .finWait1 : .lastAck)
            if let index = wire.firstIndex(where: { $0.from == side && $0.held }) {
                wire.remove(at: index)
                send(side, .finAck)
            } else {
                send(side, .fin)
            }
        case .abort(let side):
            // In SYN_SENT the other side has no connection to tear down: RFC 9293 (3.10.5) only
            // deletes the local one.
            let alone = state(side) == .synSent
            move(side, to: .closed)
            wire.removeAll { $0.from == side && $0.held }
            if !alone { send(side, .rst) }
        case .expire(let side):
            move(side, to: .closed)
        case .deliver(let side):
            guard let index = wire.firstIndex(where: { $0.from == side }) else { return }
            receive(wire.remove(at: index), at: side.other)
        }
    }

    private mutating func receive(_ segment: Segment, at side: Side) {
        let state = state(side)
        if segment.kind == .rst {
            // Whoever was listening goes back to listening; the rest ends.
            if state != .listen, state != .closed { move(side, to: state == .synReceived ? .listen : .closed) }
            return
        }
        switch (state, segment.kind) {
        case (.closed, _):
            send(side, .rst)
        case (.listen, .syn):
            move(side, to: .synReceived)
            send(side, .synAck)
        case (.synSent, .synAck):
            move(side, to: .established)
            send(side, .ack)
        default:
            if state == .synReceived { move(side, to: .established) }
            let fin = segment.kind == .fin || segment.kind == .finAck
            if segment.coversFIN { finIsAcknowledged(at: side) }
            if fin { finArrives(at: side) }
        }
    }

    private mutating func finIsAcknowledged(at side: Side) {
        switch state(side) {
        case .finWait1: move(side, to: .finWait2)
        case .closing: move(side, to: .timeWait)
        case .lastAck: move(side, to: .closed)
        default: break
        }
    }

    private mutating func finArrives(at side: Side) {
        gotFIN.insert(side)
        let open = state(side) == .established
        switch state(side) {
        case .established: move(side, to: .closeWait)
        case .finWait1: move(side, to: .closing)
        case .finWait2: move(side, to: .timeWait)
        default: break
        }
        send(side, .ack, held: open)
    }

    private mutating func send(_ side: Side, _ kind: Segment.Kind, held: Bool = false) {
        sent += 1
        wire.append(Segment(id: sent, from: side, kind: kind, coversFIN: gotFIN.contains(side) && kind != .rst, held: held))
    }

    private mutating func move(_ side: Side, to state: TCPState) {
        if side == .ana { ana = state } else { web = state }
    }

    // MARK: Ready-made paths

    package enum Route: String, Hashable, Sendable, CaseIterable {
        case normal, together, simultaneous, half, reset
    }

    private static let opening: [Action] = [.connect, .deliver(from: .ana), .deliver(from: .web), .deliver(from: .ana)]

    package static func actions(_ route: Route) -> [Action] {
        switch route {
        case .normal:
            opening + [.close(.ana), .deliver(from: .ana), .deliver(from: .web), .close(.web), .deliver(from: .web), .deliver(from: .ana), .expire(.ana)]
        case .together:
            opening + [.close(.ana), .deliver(from: .ana), .close(.web), .deliver(from: .web), .deliver(from: .ana), .expire(.ana)]
        case .simultaneous:
            opening + [.close(.ana), .close(.web), .deliver(from: .ana), .deliver(from: .web), .deliver(from: .ana), .deliver(from: .web), .expire(.ana), .expire(.web)]
        case .half:
            opening + [.close(.ana), .deliver(from: .ana), .deliver(from: .web)]
        case .reset:
            opening + [.abort(.ana), .deliver(from: .ana)]
        }
    }
}
