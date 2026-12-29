import Foundation

/// Os onze estados de uma conexão, com os nomes da RFC 9293.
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

    /// O nome que a rede de bolso mostra: ela junta e deixa de fora alguns estados.
    package var pocketName: String? {
        switch self {
        case .finWait1, .finWait2: "FIN_WAIT"
        case .closing, .lastAck: "LAST_ACK"
        case .timeWait: nil
        default: rawValue
        }
    }
}

/// As duas pontas de uma conexão e os segmentos entre elas: a Figura 5 da RFC 9293, posta para andar.
/// Cada sentido entrega na ordem em que mandou, e nada se perde.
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
        /// O ack deste segmento cobre o FIN de quem o recebe.
        package let coversFIN: Bool
        /// Um ack que ainda não saiu: ele espera um instante por uma carona no segmento seguinte.
        package var held = false
    }

    package enum Action: Hashable, Sendable {
        case connect
        case close(Side)
        case abort(Side)
        /// Entrega o segmento mais antigo que vem desta ponta.
        case deliver(from: Side)
        /// Passaram duas vidas máximas de um segmento.
        case expire(Side)
    }

    package private(set) var ana = TCPState.closed
    package private(set) var web = TCPState.listen
    package private(set) var wire: [Segment] = []
    private var sent = 0
    /// Quem já mandou FIN, para o ack seguinte saber o que cobre.
    private var gotFIN: Set<Side> = []

    package init() {}

    package func state(_ side: Side) -> TCPState { side == .ana ? ana : web }

    /// Um CLOSED de antes de conectar não é o fim.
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
            // Em SYN_SENT o outro lado não tem conexão para derrubar: a RFC 9293 (3.10.5) só apaga a daqui.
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
            // Quem estava à escuta volta a escutar; o resto acaba.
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

    // MARK: Percursos prontos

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
