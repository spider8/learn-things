import Foundation

/// Um programa que escreve pedaços pequenos, um a cada ms, e espera a resposta: o que o Nagle e o ack
/// atrasado fazem com o tempo e com a quantidade de segmentos. A aplicação de web responde quando tem todos.
package struct SmallWrites: Hashable, Sendable {
    package struct Segment: Hashable, Sendable {
        package let sent: Int
        package let arrival: Int
        package let outbound: Bool
        /// Quantos pedaços leva; 0 é um ack sozinho.
        package let pieces: Int
        /// Quantos pedaços web já tinha quando mandou isto.
        package var covers = 0
        package var response = false
    }

    package enum Happening: Hashable, Sendable {
        /// O programa escreveu o pedaço; com `held`, o Nagle o segurou.
        case writes(Int, held: Bool)
        case arrives(have: Int)
        /// O ack atrasado começou a contar.
        case waits
        case acks(late: Bool)
        /// O ack chegou, e o que estava preso saiu junto.
        case releases(Int)
        case responds
        case answered
    }

    package struct Moment: Hashable, Sendable {
        package let time: Int
        package let happening: Happening
    }

    package private(set) var segments: [Segment] = []
    package private(set) var moments: [Moment] = []
    /// Quando web tem todos os pedaços, e quando ana tem a resposta.
    package private(set) var complete = 0
    package private(set) var answered = 0

    package static let delay = 21
    /// O mínimo do ack atrasado no Linux.
    package static let patience = 40

    package init(writes: Int, nagle: Bool, delayedAck: Bool) {
        var now = 0, sent = 0, acked = 0, held = 0, have = 0, timer: Int?, next = 0
        func note(_ happening: Happening) { moments.append(Moment(time: now, happening: happening)) }
        func data(_ pieces: Int) {
            sent += pieces
            segments.append(Segment(sent: now, arrival: now + Self.delay, outbound: true, pieces: pieces))
        }
        func reply(response: Bool) {
            timer = nil
            segments.append(Segment(sent: now, arrival: now + Self.delay, outbound: false, pieces: 0, covers: have, response: response))
        }

        while answered == 0 {
            // Todo segmento leva o mesmo tempo: a ordem de chegada é a de saída.
            while next < segments.count, segments[next].arrival <= now {
                let segment = segments[next]
                next += 1
                if segment.outbound {
                    have += segment.pieces
                    note(.arrives(have: have))
                    if have == writes {
                        complete = now
                        note(.responds)
                        reply(response: true)
                    } else if !delayedAck {
                        note(.acks(late: false))
                        reply(response: false)
                    } else if timer == nil {
                        timer = now + Self.patience
                        note(.waits)
                    }
                } else if segment.response {
                    answered = now
                    note(.answered)
                } else {
                    acked = segment.covers
                    if held > 0, acked == sent {
                        note(.releases(held))
                        data(held)
                        held = 0
                    }
                }
            }
            if timer == now {
                note(.acks(late: true))
                reply(response: false)
            }
            if now < writes {
                // Nagle: com algo em voo, um pedaço pequeno espera.
                let wait = nagle && sent > acked
                note(.writes(now + 1, held: wait))
                if wait { held += 1 } else { data(1) }
            }
            now += 1
        }
    }
}
