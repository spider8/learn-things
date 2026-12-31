/// Who is left outside while a migration runs, and for how long. Times measured on 2 million rows.
package struct MigrationWindow: Hashable, Sendable {
    package enum Lock: String, Sendable {
        case accessExclusive = "ACCESS EXCLUSIVE", shareRowExclusive = "SHARE ROW EXCLUSIVE", share = "SHARE", shareUpdateExclusive = "SHARE UPDATE EXCLUSIVE"
        package var stopsReads: Bool { self == .accessExclusive }
        package var stopsWrites: Bool { self != .shareUpdateExclusive }
    }

    package struct Phase: Hashable, Sendable {
        package let sql: String, lock: Lock
        package let milliseconds: Double
        /// Reads or rewrites the whole table, and therefore grows with it.
        package let grows: Bool
    }

    package enum Task: CaseIterable, Sendable { case check, notNull, foreignKey, index, uuid, bigint, constant }
    package enum Way: CaseIterable, Sendable { case direct, phases, oneTransaction }

    package var task: Task
    package var way: Way
    package var hundredfold = false

    package init(_ task: Task, _ way: Way) {
        self.task = task
        self.way = way
    }

    package static func ways(_ task: Task) -> [Way] {
        switch task {
        case .check, .notNull, .foreignKey: Way.allCases
        case .index: [.direct, .phases]
        default: [.direct]
        }
    }

    private static func measured(_ task: Task, direct: Bool) -> [Phase] {
        func phase(_ sql: String, _ lock: Lock, _ milliseconds: Double, grows: Bool = true) -> Phase { Phase(sql: sql, lock: lock, milliseconds: milliseconds, grows: grows) }
        switch (task, direct) {
        case (.check, true): return [phase("ADD CONSTRAINT k CHECK (value > 0)", .accessExclusive, 107)]
        case (.check, false): return [phase("ADD CONSTRAINT k CHECK (value > 0) NOT VALID", .accessExclusive, 0.2, grows: false), phase("VALIDATE CONSTRAINT k", .shareUpdateExclusive, 65)]
        case (.notNull, true): return [phase("ALTER COLUMN customer_id SET NOT NULL", .accessExclusive, 36)]
        case (.notNull, false): return [phase("ADD CONSTRAINT k NOT NULL customer_id NOT VALID", .accessExclusive, 0.1, grows: false), phase("VALIDATE CONSTRAINT k", .shareUpdateExclusive, 37)]
        case (.foreignKey, true): return [phase("ADD CONSTRAINT k FOREIGN KEY (customer_id) REFERENCES customers", .shareRowExclusive, 125)]
        case (.foreignKey, false):
            return [phase("ADD CONSTRAINT k FOREIGN KEY (customer_id) REFERENCES customers NOT VALID", .shareRowExclusive, 0.2, grows: false), phase("VALIDATE CONSTRAINT k", .shareUpdateExclusive, 121)]
        case (.index, true): return [phase("CREATE INDEX", .share, 465)]
        case (.index, false): return [phase("CREATE INDEX CONCURRENTLY", .shareUpdateExclusive, 686)]
        case (.uuid, _): return [phase("ADD COLUMN u uuid DEFAULT gen_random_uuid()", .accessExclusive, 5_766)]
        case (.bigint, _): return [phase("ALTER COLUMN id TYPE bigint", .accessExclusive, 6_257)]
        case (.constant, _): return [phase("ADD COLUMN d int DEFAULT 0", .accessExclusive, 0.3, grows: false)]
        }
    }

    package var phases: [Phase] { Self.measured(task, direct: way == .direct) }
    package func time(_ phase: Phase) -> Double { phase.milliseconds * (hundredfold && phase.grows ? 100 : 1) }
    package var total: Double { phases.reduce(0) { $0 + time($1) } }

    /// In a single transaction, the lock of the first phase stays until the `COMMIT`.
    package func held(during index: Int) -> Lock { way == .oneTransaction ? phases[0].lock : phases[index].lock }

    package func blocked(_ stops: (Lock) -> Bool) -> Double {
        phases.indices.reduce(0) { $0 + (stops(held(during: $1)) ? time(phases[$1]) : 0) }
    }
}
