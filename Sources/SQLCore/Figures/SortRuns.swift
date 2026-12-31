/// A sort of 24 values with little memory, and the measurements of the same choice on the 200
/// thousand rows of `ord`.
package struct SortRuns: Sendable {
    package enum Memory: CaseIterable, Sendable { case all, some, little, topN }

    /// What the server did with `ORDER BY value` at this memory size, read from the plan and from
    /// `trace_sort`.
    package struct Measure: Sendable {
        package let workMem: String
        /// How many runs there were before each merge pass.
        package let runs: [Int]
        /// Temporary file pages written.
        package let written: Int
    }

    package static let values = [14, 5, 21, 9, 2, 18, 24, 11, 7, 16, 1, 20, 12, 23, 4, 8, 19, 13, 3, 22, 10, 6, 17, 15]

    package let memory: Memory
    /// How many values fit. In the merge, each open run takes one place.
    package let room: Int
    /// What is in each run, stage by stage. The first is the table in file order.
    package let stages: [[[Int]]]

    package init(_ memory: Memory) {
        self.memory = memory
        room = switch memory { case .all: 24; case .some: 8; case .little, .topN: 3 }
        var stages = [[Self.values]]
        if memory == .topN {
            // One place per requested row: after each chunk read, the three largest so far remain.
            for read in stride(from: 8, through: Self.values.count, by: 8) { stages.append([Array(Self.values.prefix(read).sorted(by: >).prefix(room))]) }
        } else {
            var runs = Self.pieces(Self.values, room).map { $0.sorted() }
            stages.append(runs)
            while runs.count > 1 {
                runs = Self.pieces(runs, room).map { $0.flatMap { $0 }.sorted() }
                stages.append(runs)
            }
        }
        self.stages = stages
    }

    /// How many times each value was written to disk up to the stage: the last merge already
    /// delivers, without writing.
    package func writes(through stage: Int) -> Int { memory == .topN || memory == .all ? 0 : min(stage, stages.count - 2) }

    package var measure: Measure {
        switch memory {
        case .all: Measure(workMem: "16MB", runs: [1], written: 0)
        case .some: Measure(workMem: "4MB", runs: [4], written: 836)
        case .little: Measure(workMem: "64kB", runs: [196, 33, 6], written: 2_699)
        case .topN: Measure(workMem: "64kB", runs: [], written: 0)
        }
    }

    private static func pieces<T>(_ list: [T], _ size: Int) -> [[T]] { stride(from: 0, to: list.count, by: size).map { Array(list[$0..<min($0 + size, list.count)]) } }
}
