/// What an idle session holds after each statement. Checked in `pg_stat_activity` and `pg_locks`.
public struct IdleSession: Equatable, Sendable {
    public enum Command: String, CaseIterable, Sendable {
        case begin = "BEGIN", select = "SELECT", update = "UPDATE", fail = "SELECT 1 / 0"
        case savepoint = "SAVEPOINT s", rollbackTo = "ROLLBACK TO s", commit = "COMMIT", rollback = "ROLLBACK"
    }

    public enum Level: String, CaseIterable, Sendable { case readCommitted = "READ COMMITTED", repeatableRead = "REPEATABLE READ" }

    public enum State: Character, Sendable {
        case idle = "I", inTransaction = "T", aborted = "E"

        /// How it appears in `pg_stat_activity`.
        public var name: String {
            switch self {
            case .idle: "idle"
            case .inTransaction: "idle in transaction"
            case .aborted: "idle in transaction (aborted)"
            }
        }
    }

    /// What came back from the last statement.
    public enum Answer: Equatable, Sendable {
        case none, begun, alone(Command), ran(Command), failed(whole: Bool), refused, saved, restored, ended, undone
    }

    private struct Frame: Equatable {
        var locks: Set<String> = [], wrote = false
    }

    public let level: Level
    public private(set) var log: [Command] = []
    public private(set) var answer = Answer.none
    /// The first one is the transaction; each `SAVEPOINT` adds one more.
    private var frames: [Frame] = []
    private var aborted = false, hasXid = false
    /// The snapshot that stays between statements; in `READ COMMITTED`, it never does.
    public private(set) var snapshot = false

    public init(level: Level = .readCommitted) { self.level = level }

    public var state: State { frames.isEmpty ? .idle : aborted ? .aborted : .inTransaction }

    /// The modes on `products`, from the weakest to the strongest.
    public var locks: [String] { frames.reduce(into: Set<String>()) { $0.formUnion($1.locks) }.sorted() }

    /// One for the transaction and one for each subtransaction that wrote.
    public var xids: Int { hasXid ? 1 + frames.dropFirst().count { $0.wrote } : 0 }

    public var holdsHorizon: Bool { hasXid || snapshot }

    public func allows(_ command: Command) -> Bool {
        switch command {
        case .begin: frames.isEmpty
        case .select, .update, .fail: true
        case .savepoint: !frames.isEmpty && !aborted
        case .rollbackTo: frames.count > 1
        case .commit, .rollback: !frames.isEmpty
        }
    }

    public mutating func send(_ command: Command) {
        guard allows(command) else { return }
        log.append(command)
        switch command {
        case .begin:
            frames = [Frame()]
            answer = .begun
        case .select, .update, .fail:
            answer = run(command)
        case .savepoint:
            frames.append(Frame())
            answer = .saved
        case .rollbackTo:
            frames[frames.count - 1] = Frame()
            aborted = false
            answer = .restored
        case .commit, .rollback:
            answer = command == .commit && !aborted ? .ended : .undone
            finish()
            frames = []
            aborted = false
        }
    }

    private mutating func run(_ command: Command) -> Answer {
        if frames.isEmpty { return .alone(command) }
        if aborted { return .refused }
        if level == .repeatableRead { snapshot = true }
        let top = frames.count - 1
        switch command {
        case .update:
            frames[top].locks.insert("RowExclusiveLock")
            frames[top].wrote = true
            hasXid = true
        case .fail:
            aborted = true
            frames[top] = Frame()
            // With no savepoint, what failed was the whole transaction: it releases everything even
            // before the `ROLLBACK`.
            if top == 0 { finish() }
            return .failed(whole: top == 0)
        default:
            frames[top].locks.insert("AccessShareLock")
        }
        return .ran(command)
    }

    private mutating func finish() {
        hasXid = false
        snapshot = false
    }
}
