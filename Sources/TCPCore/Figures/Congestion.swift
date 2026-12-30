import Foundation

/// O caminho das figuras de congestionamento: um enlace que leva `capacity` segmentos por ida e volta e um
/// roteador que guarda mais `queue` antes de descartar.
package struct Bottleneck: Hashable, Sendable {
    package var capacity: Int
    package var queue: Int

    package init(capacity: Int, queue: Int) {
        self.capacity = capacity
        self.queue = queue
    }

    package struct Load: Hashable, Sendable {
        /// Segmentos entregues por ida e volta do caminho vazio.
        package let delivered: Int
        package let waiting: Int
        package let dropped: Int
        /// A ida e volta, em múltiplos da do caminho vazio.
        package let roundTrip: Double
    }

    /// O que acontece com `window` segmentos no ar.
    package func load(_ window: Int) -> Load {
        let waiting = min(max(window - capacity, 0), queue)
        return Load(delivered: min(window, capacity), waiting: waiting, dropped: max(window - capacity - queue, 0),
                    roundTrip: 1 + Double(waiting) / Double(capacity))
    }
}

/// A janela de congestionamento do Reno (RFC 5681), uma ida e volta de cada vez, em segmentos. Idealizada:
/// começa em 1, e a única perda é a da fila que estoura ou a que o aluno provoca.
package struct RenoTrace: Hashable, Sendable {
    package enum Event: Hashable, Sendable { case loss, timeout }
    package enum Phase: Hashable, Sendable { case slowStart, avoidance }

    package struct Round: Hashable, Sendable {
        package let window: Int
        package let threshold: Int?
        package let phase: Phase
        /// O que aconteceu nesta ida e volta; muda a janela da seguinte.
        package let event: Event?
        package let load: Bottleneck.Load
        /// A janela da ida e volta seguinte.
        package let next: Int
    }

    /// Com menos que isto no ar, não sobram três segmentos para repetir o ack, e a perda só aparece no timeout.
    package static let fewestForDuplicates = 4

    package let path: Bottleneck
    package let rounds: [Round]

    /// - forced: o que o aluno provoca, por ida e volta.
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

/// Dois fluxos no mesmo enlace: os dois somam o mesmo a cada ida e volta, e uma perda corta os dois.
package struct SharedLink: Hashable, Sendable {
    package struct Point: Hashable, Sendable {
        package var x: Double
        package var y: Double
        /// O último corte acabou aqui.
        package var halved = false

        package init(x: Double, y: Double, halved: Bool = false) {
            self.x = x
            self.y = y
            self.halved = halved
        }

        package var gap: Double { abs(x - y) }
    }

    package let points: [Point]

    /// - decrease: por quanto a perda multiplica; 1 com `subtract` troca o corte por uma subtração.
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
