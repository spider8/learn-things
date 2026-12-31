/// A migration that reaches a table in use, and three requests from the application behind it.
public struct LockQueueStory: Sendable {
    public enum Migration: String, CaseIterable, Sendable {
        case addColumn, createIndex, concurrently, validate

        public var sql: String {
            switch self {
            case .addColumn: "ALTER TABLE orders ADD COLUMN channel text"
            case .createIndex: "CREATE INDEX ON orders (status)"
            case .concurrently: "CREATE INDEX CONCURRENTLY ON orders (status)"
            case .validate: "ALTER TABLE orders VALIDATE CONSTRAINT channel_nn"
            }
        }

        public var mode: TableLock {
            switch self {
            case .addColumn: .accessExclusive
            case .createIndex: .share
            case .concurrently, .validate: .shareUpdateExclusive
            }
        }

        /// How long the statement takes after it has the lock, in seconds: an example value.
        public var work: Double {
            switch self {
            case .addColumn: 0.005
            case .createIndex, .validate: 300
            case .concurrently: 480
            }
        }
    }

    public enum Opened: String, CaseIterable, Sendable {
        case report, update

        public var sql: String {
            switch self {
            case .report: "BEGIN; SELECT count(*) FROM orders"
            case .update: "BEGIN; UPDATE orders SET channel = 'app' WHERE id = 1"
            }
        }

        public var mode: TableLock { self == .report ? .accessShare : .rowExclusive }
    }

    /// When A finishes, counted from the migration's request.
    public static let ends = 1_200.0
    public static let timeout = 2.0
    /// The three requests from the application.
    public static let app = ["C", "D", "E"]

    public let script: LockScript
    /// The time of each step, in seconds since the migration's request.
    public let seconds: [Double]

    /// - table, transaction: the names of the two objects in the interface language.
    public init(_ migration: Migration, opened: Opened, limited: Bool, table: String, transaction: String) {
        // CONCURRENTLY takes the table lock right away and then waits, in the lock manager, for the
        // transactions that were writing to it.
        let waitsForWriter = migration == .concurrently && opened == .update
        var first: [(object: String, mode: LockMode)] = [(table, .table(opened.mode))]
        var asked: [(object: String, mode: LockMode)] = [(table, .table(migration.mode))]
        if waitsForWriter {
            first.append((transaction, .table(.exclusive)))
            asked.append((transaction, .table(.share)))
        }
        var steps: [LockScript.Step] = [
            .init("A", opened.sql, .request(first)),
            .init("B", migration.sql, .request(asked)),
            .init("C", "SELECT * FROM orders WHERE id = 7", .request([(table, .table(.accessShare))], alone: true)),
            .init("D", "UPDATE orders SET status = 'pago' WHERE id = 7", .request([(table, .table(.rowExclusive))], alone: true)),
            .init("E", "SELECT * FROM orders WHERE id = 8", .request([(table, .table(.accessShare))], alone: true)),
        ]
        var seconds = [-600, 0, 0.5, 1, 1.5]
        let waits = LockScript(sessions: ["A", "B", "C", "D", "E"], steps).moments[1].waiting["B"] != nil
        if waits, limited {
            steps.append(.init("B", migration.sql, .fail("55P03", aborts: true)))
            seconds.append(Self.timeout)
        } else {
            if waits {
                steps.append(.init("A", "COMMIT", .end))
                seconds.append(Self.ends)
            }
            steps.append(.init("B", migration.sql, .end))
            seconds.append((waits ? Self.ends : 0) + migration.work)
        }
        script = LockScript(sessions: ["A", "B", "C", "D", "E"], steps)
        self.seconds = seconds
    }

    /// How long the application has had someone stalled, at the step: from the first that waited
    /// until now, or until the last one gets in.
    public func stalled(at step: Int) -> Double {
        guard let first = (0...step).first(where: { !stuck(at: $0).isEmpty }) else { return 0 }
        let last = (first...step).first { stuck(at: $0).isEmpty } ?? step
        return seconds[last] - seconds[first]
    }

    /// Which application requests are waiting at the step.
    public func stuck(at step: Int) -> [String] { Self.app.filter { script.moments[step].waiting[$0] != nil } }
}
