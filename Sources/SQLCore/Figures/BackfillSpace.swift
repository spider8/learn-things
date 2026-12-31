/// The file of a 1-million-row table while a new column is being filled. The starting sizes and
/// that of the new version were measured; the rest is arithmetic, and the test compares it with the
/// server.
package struct BackfillSpace: Sendable {
    package enum Way: CaseIterable, Sendable { case once, batches, vacuumed }

    package struct Moment: Sendable, Equatable {
        /// Pages with the old version still valid, with dead rows, free, and with the new version.
        package var old: Double, dead = 0.0, free = 0.0, new = 0.0
        package var batch = 0
        package var vacuum = false
        /// The transaction hasn't finished yet, and the old versions can't be removed.
        package var open = false
        package var pages: Double { old + dead + free + new }
    }

    package static let before = 8_333.0, written = 10_299.0, batches = 20, rows = 1_000_000

    package let way: Way
    package let moments: [Moment]

    package init(_ way: Way, before: Double = before, written: Double = written, batches: Int = batches) {
        self.way = way
        var now = Moment(old: before), all = [now]
        func write(_ share: Double) {
            let need = written * share
            now.free = max(0, now.free - need)
            now.new += need
            now.old -= before * share
            now.dead += before * share
            now.vacuum = false
        }
        func clean() {
            now.free += now.dead
            now.dead = 0
            now.vacuum = true
            all.append(now)
        }
        if way == .once {
            write(1)
            now.open = true
            all.append(now)
            now.open = false
            all.append(now)
            clean()
        } else {
            for batch in 1...batches {
                write(1 / Double(batches))
                now.batch = batch
                all.append(now)
                if way == .vacuumed { clean() }
            }
            if way == .batches { clean() }
        }
        moments = all
    }

    /// The moments the figure shows: the first batches up close, and the end.
    package var shown: [Int] {
        switch way {
        case .once: Array(moments.indices)
        case .batches: [0, 1, 2, 10, 20, 21]
        case .vacuumed: [0, 1, 2, 3, 4, 20, 40]
        }
    }
    /// The rows that are locked at once.
    package var locked: Int { way == .once ? Self.rows : Self.rows / Self.batches }
}
