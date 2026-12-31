import Foundation

/// The path of the congestion figures: a link that carries `capacity` segments per round trip and a
/// router that holds `queue` more before dropping.
package struct Bottleneck: Hashable, Sendable {
    package var capacity: Int
    package var queue: Int

    package init(capacity: Int, queue: Int) {
        self.capacity = capacity
        self.queue = queue
    }

    package struct Load: Hashable, Sendable {
        /// Segments delivered per round trip of the empty path.
        package let delivered: Int
        package let waiting: Int
        package let dropped: Int
        /// The round trip, in multiples of the empty path's.
        package let roundTrip: Double
    }

    /// What happens with `window` segments in flight.
    package func load(_ window: Int) -> Load {
        let waiting = min(max(window - capacity, 0), queue)
        return Load(delivered: min(window, capacity), waiting: waiting, dropped: max(window - capacity - queue, 0),
                    roundTrip: 1 + Double(waiting) / Double(capacity))
    }
}

/// Reno's congestion window (RFC 5681), one round trip at a time, in segments. Idealized: it starts
/// at 1, and the only loss is that of the overflowing queue or the one the learner causes.
package struct RenoTrace: Hashable, Sendable {
    package enum Event: Hashable, Sendable { case loss, timeout }
    package enum Phase: Hashable, Sendable { case slowStart, avoidance }

    package struct Round: Hashable, Sendable {
        package let window: Int
        package let threshold: Int?
        package let phase: Phase
        /// What happened in this round trip; changes the next one's window.
        package let event: Event?
        package let load: Bottleneck.Load
        /// The next round trip's window.
        package let next: Int
    }

    /// With fewer than this in flight, there aren't three segments left to repeat the ack, and the
    /// loss only shows up on timeout.
    package static let fewestForDuplicates = 4

    package let path: Bottleneck
    package let rounds: [Round]

    /// - forced: what the learner causes, by round trip.
    package init(path: Bottleneck, rounds count: Int, forced: [Int: Event] = [:]) {
        self.path = path
        var window = 1, threshold: Int?
        rounds = (0..<count).map { round in
            let load = path.load(window)
            var event = forced[round] ?? (load.dropped > 0 ? .loss : nil)
            if event == .loss, window < Self.fewestForDuplicates { event = .timeout }
            let phase = window < threshold ?? .max ? Phase.slowStart : .avoidance
            let half = max(window / 2, 2)
            let next = switch event {
            case .loss: half
            case .timeout: 1
            case nil: phase == .slowStart ? min(window * 2, threshold ?? .max) : window + 1
            }
            defer {
                window = next
                if event != nil { threshold = half }
            }
            return Round(window: window, threshold: threshold, phase: phase, event: event, load: load, next: next)
        }
    }
}

/// Two flows on the same link: both add the same amount each round trip, and a loss cuts both.
package struct SharedLink: Hashable, Sendable {
    package struct Point: Hashable, Sendable {
        package var x: Double
        package var y: Double
        /// The last cut ended here.
        package var halved = false

        package init(x: Double, y: Double, halved: Bool = false) {
            self.x = x
            self.y = y
            self.halved = halved
        }

        package var gap: Double { abs(x - y) }
    }

    package let points: [Point]

    /// - decrease: what a loss multiplies by; 1 with `subtract` replaces the cut with a subtraction.
    package init(from start: Point, capacity: Double, rounds: Int, decrease: Double = 0.5, subtract: Double = 0) {
        var points = [start], now = start
        while points.count < rounds {
            if now.x + now.y > capacity {
                now = Point(x: max(now.x * decrease - subtract, 0), y: max(now.y * decrease - subtract, 0), halved: true)
            } else {
                now = Point(x: now.x + 1, y: now.y + 1)
            }
            points.append(now)
        }
        self.points = points
    }
}
