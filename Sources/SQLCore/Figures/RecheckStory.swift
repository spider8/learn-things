/// What a write statement does when the row it found is locked: it searches in the snapshot, waits,
/// and rechecks only the candidates against the newest version (`EvalPlanQual`).
public struct RecheckStory: Sendable {
    public enum Command: String, CaseIterable, Sendable {
        case equals, atLeast, byID, withdraw

        public var sql: String {
            switch self {
            case .equals: "DELETE FROM site WHERE hits = 10"
            case .atLeast: "DELETE FROM site WHERE hits >= 10"
            case .byID: "UPDATE site SET hits = hits + 1 WHERE id = 2"
            case .withdraw: "UPDATE accounts SET balance = balance - 80 WHERE id = 1 AND balance >= 80"
            }
        }

        /// A's statement, which arrived first.
        public var other: String {
            self == .withdraw ? "UPDATE accounts SET balance = balance - 80 WHERE id = 1 AND balance >= 80" : "UPDATE site SET hits = hits + 1"
        }

        public var table: String { self == .withdraw ? "accounts" : "site" }
        public var column: String { self == .withdraw ? "balance" : "hits" }
        public var isDelete: Bool { self == .equals || self == .atLeast }
        public var start: [Int] { self == .withdraw ? [100] : [9, 10] }

        func other(_ value: Int) -> Int { self == .withdraw ? value - 80 : value + 1 }

        func matches(id: Int, _ value: Int) -> Bool {
            switch self {
            case .equals: value == 10
            case .atLeast: value >= 10
            case .byID: id == 2
            case .withdraw: value >= 80
            }
        }

        /// The condition with the value in place of the column.
        public func test(id: Int, _ value: Int) -> String {
            switch self {
            case .equals: "\(value) = 10"
            case .atLeast: "\(value) >= 10"
            case .byID: "id \(id) = 2"
            case .withdraw: "\(value) >= 80"
            }
        }
    }

    public enum Phase: Int, CaseIterable, Sendable, Comparable {
        case otherWrites, search, wait, otherCommits, recheck, result

        public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
    }

    public struct Line: Sendable, Equatable {
        public let id: Int
        /// The value in B's snapshot.
        public let photo: Int
        /// The value after A's `COMMIT`.
        public let newest: Int
        public let candidate: Bool
        /// Whether the new version still qualifies. Only the candidates are asked.
        public let passes: Bool
        /// What stays in the table at the end; `nil` if the row was deleted.
        public let final: Int?
    }

    public let command: Command
    public let level: IsolationLevel
    public let lines: [Line]
    /// In `REPEATABLE READ` the new version is not checked: the transaction fails.
    public var fails: Bool { level != .readCommitted }
    public var affected: Int { lines.count { $0.passes } }
    public var tag: String { fails ? "40001" : "\(command.isDelete ? "DELETE" : "UPDATE") \(affected)" }

    public init(_ command: Command, at level: IsolationLevel) {
        self.command = command
        self.level = level
        lines = command.start.enumerated().map { index, value in
            let id = index + 1, newest = command.other(value)
            let candidate = command.matches(id: id, value)
            let passes = level == .readCommitted && candidate && command.matches(id: id, newest)
            let final: Int? = !passes ? newest : command.isDelete ? nil : command == .withdraw ? newest - 80 : newest + 1
            return Line(id: id, photo: value, newest: newest, candidate: candidate, passes: passes, final: final)
        }
    }
}
