/// Two goroutines with one `total++` each, opened up into its three steps. The learner picks which one moves.
package struct IncrementSketch: Equatable, Sendable {
    package enum Stage: Int, CaseIterable, Sendable { case read, add, write, done }

    package static let start = 41
    package let locked: Bool
    package private(set) var total = start
    package private(set) var stages = [Stage.read, .read]
    /// The value each one carries in hand; nil before reading and after writing.
    package private(set) var hands: [Int?] = [nil, nil]
    package private(set) var order: [Int] = []

    package init(locked: Bool) { self.locked = locked }

    package var isOver: Bool { stages.allSatisfy { $0 == .done } }

    /// With the lock, the one that hasn't read yet waits for the other to write.
    package func waits(_ side: Int) -> Bool {
        locked && stages[side] == .read && [.add, .write].contains(stages[1 - side])
    }

    package func canMove(_ side: Int) -> Bool { stages[side] != .done && !waits(side) }

    /// The other one wrote after this one's read: the value in hand is no longer the one in memory.
    package func isStale(_ side: Int) -> Bool {
        guard hands[side] != nil else { return false }
        return stages[1 - side] == .done && order.lastIndex(of: 1 - side)! > order.firstIndex(of: side)!
    }

    package mutating func move(_ side: Int) {
        guard canMove(side) else { return }
        switch stages[side] {
        case .read: hands[side] = total; stages[side] = .add
        case .add: hands[side]! += 1; stages[side] = .write
        case .write: total = hands[side]!; hands[side] = nil; stages[side] = .done
        case .done: break
        }
        order.append(side)
    }

    /// All the possible orders, and the total each one gives.
    package static func outcomes(locked: Bool) -> [[Int]: Int] {
        var all: [[Int]: Int] = [:]
        func walk(_ sketch: IncrementSketch) {
            if sketch.isOver { all[sketch.order] = sketch.total; return }
            for side in 0...1 where sketch.canMove(side) {
                var next = sketch
                next.move(side)
                walk(next)
            }
        }
        walk(IncrementSketch(locked: locked))
        return all
    }
}

/// A stretch on a goroutine's timeline: waiting or inside.
package struct TimeSpan: Equatable, Sendable {
    package let start: Int
    package let end: Int
    package let waiting: Bool
}

/// Five goroutines that arrive at a lock, one per unit of time, and how long each one waits.
package struct LockQueueSketch: Equatable, Sendable {
    package enum Lock: CaseIterable, Sendable { case mutex, readWrite }

    /// The others only read; the third one writes.
    package static let writer = 2
    package static let count = 5

    /// What the caption tells: nobody met, one at a time, or readers together until the writer arrives.
    package enum Story: Sendable { case nobodyMeets, oneAtATime, readersTogether }

    package let rows: [[TimeSpan]]
    package let end: Int
    package let waited: Int
    package let story: Story

    /// - inside: how long each one holds the lock.
    package init(_ lock: Lock, inside: Int) {
        var rows: [[TimeSpan]] = []
        // When the last batch of readers leaves, and when the last writer leaves.
        var readersEnd = 0, writerEnd = 0
        for arrival in 0..<Self.count {
            let writes = lock == .mutex || arrival == Self.writer
            // The writer waits for everyone; the reader, only for the writer that arrived before
            // it, even if that writer is still in the queue.
            let start = writes ? max(arrival, readersEnd, writerEnd) : max(arrival, writerEnd)
            let end = start + inside
            if writes { writerEnd = end } else { readersEnd = max(readersEnd, end) }
            rows.append((start > arrival ? [TimeSpan(start: arrival, end: start, waiting: true)] : []) + [TimeSpan(start: start, end: end, waiting: false)])
        }
        self.rows = rows
        end = max(readersEnd, writerEnd)
        waited = rows.joined().filter(\.waiting).reduce(0) { $0 + $1.end - $1.start }
        story = waited == 0 ? .nobodyMeets : lock == .mutex ? .oneAtATime : .readersTogether
    }
}

/// Tasks in a queue and workers that take the next one as soon as they finish the previous one.
package struct WorkerSketch: Equatable, Sendable {
    package struct Job: Equatable, Sendable {
        package let task: Int
        package let start: Int
        package let end: Int
    }

    /// Six similar tasks, in tens of milliseconds.
    package static let similar = [4, 2, 3, 1, 2, 4]
    /// The same 160 ms of work, almost all in a single task.
    package static let lopsided = [1, 1, 1, 1, 1, 11]

    /// One row per worker.
    package let rows: [[Job]]
    package var end: Int { rows.compactMap { $0.last?.end }.max() ?? 0 }

    package init(workers: Int, durations: [Int] = similar) {
        var rows = Array(repeating: [Job](), count: workers)
        for (task, duration) in durations.enumerated() {
            let free = rows.indices.min { (rows[$0].last?.end ?? 0, $0) < (rows[$1].last?.end ?? 0, $1) }!
            let start = rows[free].last?.end ?? 0
            rows[free].append(Job(task: task, start: start, end: start + duration))
        }
        self.rows = rows
    }
}
