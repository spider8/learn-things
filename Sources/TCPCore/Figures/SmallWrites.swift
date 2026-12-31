import Foundation

/// A program that writes small pieces, one per ms, and waits for the reply: what Nagle and delayed
/// ack do to the time and to the number of segments. web's application replies when it has all of
/// them.
package struct SmallWrites: Hashable, Sendable {
    package struct Segment: Hashable, Sendable {
        package let sent: Int
        package let arrival: Int
        package let outbound: Bool
        /// How many pieces it carries; 0 is an ack on its own.
        package let pieces: Int
        /// How many pieces web already had when it sent this.
        package var covers = 0
        package var response = false
    }

    package enum Happening: Hashable, Sendable {
        /// The program wrote the piece; with `held`, Nagle held it back.
        case writes(Int, held: Bool)
        case arrives(have: Int)
        /// The delayed ack started counting.
        case waits
        case acks(late: Bool)
        /// The ack arrived, and what was stuck went out with it.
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
    /// When web has all the pieces, and when ana has the reply.
    package private(set) var complete = 0
    package private(set) var answered = 0

    package static let delay = 21
    /// The minimum delayed ack on Linux.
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
            // Every segment takes the same time: arrival order is departure order.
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
                // Nagle: with something in flight, a small piece waits.
                let wait = nagle && sent > acked
                note(.writes(now + 1, held: wait))
                if wait { held += 1 } else { data(1) }
            }
            now += 1
        }
    }
}
