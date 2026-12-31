/// `UPDATE … SET position = position + 1` linha a linha, com a unicidade conferida em três momentos.
public struct UniqueCheckStory: Sendable {
    public enum Check: String, CaseIterable, Sendable {
        /// `UNIQUE` comum.
        case row
        /// `DEFERRABLE INITIALLY IMMEDIATE`
        case statement
        /// `SET CONSTRAINTS … DEFERRED`
        case commit
    }

    public enum Phase: Sendable, Equatable {
        case start
        /// A linha que acabou de mudar.
        case row(Int)
        case statementEnd, commit
        case failed(Int)
    }

    public struct Moment: Sendable, Equatable {
        public let phase: Phase
        public let positions: [Int]
        /// Os valores que aparecem duas vezes no índice.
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
