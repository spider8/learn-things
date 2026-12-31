/// A coluna `users.full_name` virando `name`, passo a passo, com quatro servidores da aplicação no ar.
/// Em cada passo todos gravam e leem, e o modelo responde o que o PostgreSQL responderia.
package struct SchemaWalk: Sendable {
    package enum Path: CaseIterable, Sendable { case expandContract, rename, noTrigger, earlyDrop }

    /// - v1: só conhece `full_name`. - v2: lê `name` e grava as duas. - v3: só conhece `name`.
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

    /// O que um servidor recebeu ao gravar uma linha e ler a tabela.
    package struct Reply: Hashable, Sendable {
        /// O SQLSTATE da gravação, ou nulo se passou: `42703` é coluna que não existe, `23502` é `NOT NULL`.
        package var write: String?
        package var read: String?
        /// As linhas em que a coluna que ele lê está nula.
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

    /// Os ids das linhas gravadas em todo passo: a de uma versão e a da outra.
    package static let written = (first: 900_002, last: 900_001)

    package let moments: [Moment]

    /// - rollback: em cada passo, a aplicação volta uma versão antes de gravar e ler.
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
            // Voltar a versão é um "e se": as linhas do ensaio não ficam para o passo seguinte.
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

    /// O erro que a gravação desta versão recebe neste esquema.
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

    /// Se uma versão inteira do código funciona com o esquema, sem olhar as linhas que já estão lá.
    package static func works(_ version: Version, _ schema: Schema) -> Bool { failure(version, schema) == nil && schema[version.select] != .none }
}
