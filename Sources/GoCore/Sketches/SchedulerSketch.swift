/// Onde cada goroutine está enquanto o agendador trabalha: rodando numa vaga, na fila de uma vaga, na
/// fila geral, parada ou terminada. A `main` é a 0.
package struct SchedulerSketch: Sendable {
    package enum Move: Equatable, Sendable {
        case start
        case launchSix
        /// Uma vaga vazia leva metade da fila da outra.
        case steal
        case mainWaits
        case receiveFromEmpty(Int)
        case sendWakes(sender: Int, receiver: Int)
        /// Dez milissegundos sem parar sozinha: vai para o fim da fila geral.
        case preempt(Int)
        case allDone
    }

    package struct Step: Equatable, Sendable {
        package let move: Move
        /// Uma por vaga: quem roda nela.
        package let running: [Int?]
        /// Uma por vaga, a próxima primeiro.
        package let queues: [[Int]]
        package let global: [Int]
        package let parked: [Int]
        package let done: [Int]
    }

    package static let goroutines = 0...6

    /// O roteiro com uma ou duas vagas. A última lançada passa na frente das outras na fila da vaga: é o
    /// `runnext` do `runtime/proc.go`.
    package static func steps(slots: Int) -> [Step] {
        slots == 1 ? [
            Step(move: .start, running: [0], queues: [[]], global: [], parked: [], done: []),
            Step(move: .launchSix, running: [0], queues: [[6, 1, 2, 3, 4, 5]], global: [], parked: [], done: []),
            Step(move: .mainWaits, running: [6], queues: [[1, 2, 3, 4, 5]], global: [], parked: [0], done: []),
            Step(move: .receiveFromEmpty(6), running: [1], queues: [[2, 3, 4, 5]], global: [], parked: [0, 6], done: []),
            Step(move: .sendWakes(sender: 1, receiver: 6), running: [1], queues: [[6, 2, 3, 4, 5]], global: [], parked: [0], done: []),
            Step(move: .preempt(1), running: [6], queues: [[2, 3, 4, 5]], global: [1], parked: [0], done: []),
            Step(move: .allDone, running: [0], queues: [[]], global: [], parked: [], done: [1, 2, 3, 4, 5, 6]),
        ] : [
            Step(move: .start, running: [0, nil], queues: [[], []], global: [], parked: [], done: []),
            Step(move: .launchSix, running: [0, nil], queues: [[6, 1, 2, 3, 4, 5], []], global: [], parked: [], done: []),
            Step(move: .steal, running: [0, 3], queues: [[6, 4, 5], [1, 2]], global: [], parked: [], done: []),
            Step(move: .mainWaits, running: [6, 3], queues: [[4, 5], [1, 2]], global: [], parked: [0], done: []),
            Step(move: .receiveFromEmpty(3), running: [6, 1], queues: [[4, 5], [2]], global: [], parked: [0, 3], done: []),
            Step(move: .sendWakes(sender: 6, receiver: 3), running: [6, 1], queues: [[3, 4, 5], [2]], global: [], parked: [0], done: []),
            Step(move: .preempt(1), running: [6, 2], queues: [[3, 4, 5], []], global: [1], parked: [0], done: []),
            Step(move: .allDone, running: [0, nil], queues: [[], []], global: [], parked: [], done: [1, 2, 3, 4, 5, 6]),
        ]
    }
}
