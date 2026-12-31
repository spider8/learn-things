/// `UPDATE … SET position = position + 1` row by row, with uniqueness checked at three moments.
public struct UniqueCheckStory: Sendable {
    public enum Check: String, CaseIterable, Sendable {
        /// Plain `UNIQUE`.
        case row
        /// `DEFERRABLE INITIALLY IMMEDIATE`
        case statement
        /// `SET CONSTRAINTS … DEFERRED`
        case commit
    }

    public enum Phase: Sendable, Equatable {
        case start
        /// The row that just changed.
        case row(Int)
        case statementEnd, commit
        case failed(Int)
    }

    public struct Moment: Sendable, Equatable {
        public let phase: Phase
        public let positions: [Int]
        /// The values that appear twice in the index.
        public var doubled: Set<Int> { Set(positions.filter { value in positions.count { $0 == value } > 1 }) }
    }

    public static let names = ["Rita", "Saulo", "Tânia", "Ulisses"]
    public let moments: [Moment]

    public init(_ check: Check) {
        var positions = [1, 2, 3, 4], moments = [Moment(phase: .start, positions: positions)]
        for i in positions.indices {
            positions[i] += 1
            let clash = positions.count { $0 == positions[i] } > 1
            if check == .row, clash {
                moments.append(Moment(phase: .failed(i), positions: positions))
                self.moments = moments
                return
            }
            moments.append(Moment(phase: .row(i), positions: positions))
        }
        moments.append(Moment(phase: .statementEnd, positions: positions))
        if check == .commit { moments.append(Moment(phase: .commit, positions: positions)) }
        self.moments = moments
    }
}
