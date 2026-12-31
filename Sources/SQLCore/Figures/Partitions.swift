/// The 12 partitions of `events`, from chapter 17, and the moment each `WHERE` removes one of them
/// from the plan. `PartitionFigureTests` runs each case in the server.
public enum EventPartitions {
    /// The rows and pages of each month of 2025.
    public static let rows = [8165, 7376, 8166, 7902, 8166, 7903, 8165, 8166, 7903, 8166, 7902, 8020]
    public static let pages = [64, 58, 64, 62, 64, 62, 64, 64, 62, 64, 62, 63]

    /// The moments at which a partition can be dropped from the plan.
    public enum Moment: Int, CaseIterable, Sendable { case planning, startup, execution }

    public struct Pruning: Identifiable, Sendable {
        public let id: String
        public let condition: String
        /// The statement the figure represents, with what it needs first.
        public var setup: String?
        public let query: String
        /// When the database learns the value; nil when it never does.
        public let known: Moment?
        public let value: String
        /// The partitions read in each pass of the execution, from 0 to 11.
        public let read: [[Int]]
        /// The total pages read.
        public let pages: Int

        public var kept: Set<Int> { Set(read.joined()) }
    }

    public static let prunings: [Pruning] = [
        Pruning(id: "constant", condition: "created_at >= '2025-03-01'\n  AND created_at < '2025-04-01'",
                query: "SELECT count(*) FROM events WHERE created_at >= '2025-03-01' AND created_at < '2025-04-01'",
                known: .planning, value: "2025-03-01", read: [[2]], pages: 64),
        Pruning(id: "parameter", condition: "created_at >= $1\n  AND created_at < $1 + interval '1 month'",
                setup: "SET LOCAL plan_cache_mode = force_generic_plan; PREPARE figura(timestamptz) AS SELECT count(*) FROM events WHERE created_at >= $1 AND created_at < $1 + interval '1 month'",
                query: "EXECUTE figura('2025-03-01')",
                known: .startup, value: "$1 = 2025-03-01", read: [[2]], pages: 64),
        Pruning(id: "subquery", condition: "created_at >=\n  (SELECT timestamptz '2025-11-15 00:00:00-03')",
                query: "SELECT count(*) FROM events WHERE created_at >= (SELECT timestamptz '2025-11-15 00:00:00-03')",
                known: .execution, value: "2025-11-15", read: [[10, 11]], pages: 125),
        Pruning(id: "join", condition: "e.created_at = v.t",
                setup: "CREATE INDEX ON events (created_at)",
                query: "SELECT e.id, e.type FROM (VALUES (timestamptz '2025-03-01 00:02:56-03'), (timestamptz '2025-07-01 00:05:12-03')) AS v(t) JOIN events e ON e.created_at = v.t",
                known: .execution, value: "v.t", read: [[2], [6]], pages: 6),
        Pruning(id: "function", condition: "date_trunc('month', created_at)\n  = '2025-03-01'",
                query: "SELECT count(*) FROM events WHERE date_trunc('month', created_at) = '2025-03-01'",
                known: nil, value: "", read: [Array(0..<12)], pages: 753),
    ]
}
