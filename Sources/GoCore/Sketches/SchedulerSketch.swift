/// Where each goroutine is while the scheduler works: running in a slot, in a slot's queue, in the
/// global queue, stopped or finished. `main` is 0.
package struct SchedulerSketch: Sendable {
    package enum Move: Equatable, Sendable {
        case start
        case launchSix
        /// An empty slot takes half of the other one's queue.
        case steal
        case mainWaits
        case receiveFromEmpty(Int)
        case sendWakes(sender: Int, receiver: Int)
        /// Ten milliseconds without stopping on its own: it goes to the end of the global queue.
        case preempt(Int)
        case allDone
    }

    package struct Step: Equatable, Sendable {
        package let move: Move
        /// One per slot: who runs in it.
        package let running: [Int?]
        /// One per slot, the next one first.
        package let queues: [[Int]]
        package let global: [Int]
        package let parked: [Int]
        package let done: [Int]
    }

    package static let goroutines = 0...6

    /// The script with one or two slots. The last one launched jumps ahead of the others in the
    /// slot's queue: it's the `runnext` of `runtime/proc.go`.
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
