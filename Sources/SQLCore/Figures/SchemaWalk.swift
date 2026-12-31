/// The `users.full_name` column turning into `name`, step by step, with four application servers
/// running. At each step all of them write and read, and the model answers what PostgreSQL would
/// answer.
package struct SchemaWalk: Sendable {
    package enum Path: CaseIterable, Sendable { case expandContract, rename, noTrigger, earlyDrop }

    /// - v1: only knows `full_name`. - v2: reads `name` and writes both. - v3: only knows `name`.
    package enum Version: Int, CaseIterable, Sendable {
        case v1 = 1, v2, v3
        package var insert: [String] { self == .v1 ? ["full_name"] : self == .v2 ? ["full_name", "name"] : ["name"] }
        package var select: String { self == .v1 ? "full_name" : "name" }
        package var previous: Version { Version(rawValue: rawValue - 1) ?? .v1 }
    }

    package struct Row: Hashable, Sendable {
        package let id: Int
        package var old: String?
        package var new: String?
        package subscript(column: String) -> String? { column == "name" ? new : old }
    }

    package struct Schema: Hashable, Sendable {
        package enum Column: Sendable { case none, optional, required }
        package var old = Column.required
        package var new = Column.none
        package var trigger = false
        package subscript(column: String) -> Column { column == "name" ? new : old }
    }

    package enum Change: Sendable {
        case add, trigger, backfill, contract, drop, rename
        package var sql: [String] {
            switch self {
            case .add: ["ALTER TABLE users ADD COLUMN name text"]
            case .trigger: ["CREATE TRIGGER users_sync_name BEFORE INSERT OR UPDATE ON users FOR EACH ROW EXECUTE FUNCTION users_sync_name()"]
            case .backfill: ["UPDATE users SET name = full_name WHERE name IS DISTINCT FROM full_name"]
            case .contract: ["ALTER TABLE users ALTER COLUMN full_name DROP NOT NULL", "ALTER TABLE users ALTER COLUMN name SET NOT NULL", "DROP TRIGGER IF EXISTS users_sync_name ON users"]
            case .drop: ["DROP TRIGGER IF EXISTS users_sync_name ON users", "ALTER TABLE users DROP COLUMN full_name"]
            case .rename: ["ALTER TABLE users RENAME COLUMN full_name TO name"]
            }
        }
    }

    /// What a server received when writing a row and reading the table.
    package struct Reply: Hashable, Sendable {
        /// The SQLSTATE of the write, or nil if it passed: `42703` is a column that doesn't exist,
        /// `23502` is `NOT NULL`.
        package var write: String?
        package var read: String?
        /// The rows where the column it reads is null.
        package var missing: [Int] = []
        package var works: Bool { write == nil && read == nil && missing.isEmpty }
    }

    package struct Moment: Sendable {
        package var change: Change?
        package var servers: [Version]
        package var schema = Schema()
        package var rows: [Row] = []
        package var replies: [Reply] = []
    }

    /// The ids of the rows written at every step: that of one version and that of the other.
    package static let written = (first: 900_002, last: 900_001)

    package let moments: [Moment]

    /// - rollback: at each step, the application goes back one version before writing and reading.
    package init(_ path: Path, rollback: Bool = false) {
        let v1 = Version.v1, v2 = Version.v2, v3 = Version.v3
        let script: [(Change?, [Version])] = switch path {
        case .expandContract: [
            (nil, [v1, v1, v1, v1]), (.add, [v1, v1, v1, v1]), (.trigger, [v1, v1, v1, v1]), (.backfill, [v1, v1, v1, v1]),
            (nil, [v2, v2, v1, v1]), (nil, [v2, v2, v2, v2]), (nil, [v3, v3, v2, v2]), (nil, [v3, v3, v3, v3]), (.contract, [v3, v3, v3, v3]), (.drop, [v3, v3, v3, v3]),
        ]
        case .rename: [(nil, [v1, v1, v1, v1]), (nil, [v3, v3, v1, v1]), (.rename, [v3, v3, v1, v1]), (nil, [v3, v3, v3, v3])]
        case .noTrigger: [(nil, [v1, v1, v1, v1]), (.add, [v1, v1, v1, v1]), (.backfill, [v1, v1, v1, v1]), (nil, [v2, v2, v1, v1]), (nil, [v2, v2, v2, v2])]
        case .earlyDrop: [
            (nil, [v1, v1, v1, v1]), (.add, [v1, v1, v1, v1]), (.trigger, [v1, v1, v1, v1]), (.backfill, [v1, v1, v1, v1]),
            (nil, [v2, v2, v2, v2]), (.drop, [v2, v2, v2, v2]), (nil, [v3, v3, v3, v3]),
        ]
        }
        var schema = Schema(), rows = [Row(id: 1, old: "Usuário 1")]
        moments = script.map { change, servers in
            if let change { (schema, rows) = Self.apply(change, schema, rows) }
            var after = rows, replies = [Reply]()
            let running = rollback ? servers.map(\.previous) : servers
            for (id, server) in [(Self.written.last, running.last!), (Self.written.first, running[0])] {
                guard let row = Self.write(server, id, schema) else { continue }
                after.removeAll { $0.id == id }
                after.append(row)
            }
            after.sort { $0.id < $1.id }
            for server in running {
                var reply = Reply(write: Self.failure(server, schema))
                if schema[server.select] == .none { reply.read = "42703" } else { reply.missing = after.filter { $0[server.select] == nil }.map(\.id) }
                replies.append(reply)
            }
            // Going back a version is a "what if": the trial rows don't carry over to the next step.
            if !rollback { rows = after }
            return Moment(change: change, servers: running, schema: schema, rows: after, replies: replies)
        }
    }

    private static func apply(_ change: Change, _ schema: Schema, _ rows: [Row]) -> (Schema, [Row]) {
        var schema = schema, rows = rows
        switch change {
        case .add: schema.new = .optional
        case .trigger: schema.trigger = true
        case .backfill: for i in rows.indices { rows[i].new = rows[i].old }
        case .contract: (schema.old, schema.new, schema.trigger) = (.optional, .required, false)
        case .drop:
            (schema.old, schema.trigger) = (.none, false)
            for i in rows.indices { rows[i].old = nil }
        case .rename:
            (schema.old, schema.new) = (.none, .required)
            for i in rows.indices { (rows[i].new, rows[i].old) = (rows[i].old, nil) }
        }
        return (schema, rows)
    }

    /// The error this version's write gets on this schema.
    package static func failure(_ version: Version, _ schema: Schema) -> String? {
        if version.insert.contains(where: { schema[$0] == .none }) { return "42703" }
        let missing = ["full_name", "name"].contains { schema[$0] == .required && !version.insert.contains($0) }
        return missing && !schema.trigger ? "23502" : nil
    }

    private static func write(_ version: Version, _ id: Int, _ schema: Schema) -> Row? {
        guard failure(version, schema) == nil else { return nil }
        let text = "Escrito pela v\(version.rawValue)"
        func value(_ column: String) -> String? { schema[column] != .none && (version.insert.contains(column) || schema.trigger) ? text : nil }
        return Row(id: id, old: value("full_name"), new: value("name"))
    }

    /// Whether a whole version of the code works with the schema, without looking at the rows already there.
    package static func works(_ version: Version, _ schema: Schema) -> Bool { failure(version, schema) == nil && schema[version.select] != .none }
}
