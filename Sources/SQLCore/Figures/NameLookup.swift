/// A name without a schema inside a `SECURITY DEFINER` function, and the stack of schemas where it
/// is looked up.
package struct NameLookup: Hashable, Sendable {
    package enum Target: CaseIterable, Sendable { case function, table }
    package enum Caller: CaseIterable, Sendable {
        case usual, trapFirst, trapOnly
        package var path: [String] {
            switch self {
            case .usual: ["c27"]
            case .trapFirst: ["trap", "pg_catalog", "c27"]
            case .trapOnly: ["trap", "c27"]
            }
        }
    }
    package enum Clause: CaseIterable, Sendable {
        case none, onlySchema, safe, empty
        package var path: [String]? {
            switch self {
            case .none: nil
            case .onlySchema: ["c27"]
            case .safe: ["pg_catalog", "c27", "pg_temp"]
            case .empty: []
            }
        }
    }

    package var target: Target
    package var caller: Caller
    package var clause: Clause

    package init(_ target: Target, _ caller: Caller, _ clause: Clause) {
        (self.target, self.caller, self.clause) = (target, caller, clause)
    }

    package var written: [String] { clause.path ?? caller.path }

    /// The schemas in search order. `pg_temp` and `pg_catalog` go to the top when nobody names them.
    package var order: [String] {
        (written.contains("pg_temp") ? [] : ["pg_temp"]) + (written.contains("pg_catalog") ? [] : ["pg_catalog"]) + written
    }

    /// For functions and operators, PostgreSQL skips the temporary schema.
    package func skips(_ schema: String) -> Bool { target == .function && schema == "pg_temp" }

    package func holds(_ schema: String) -> Bool {
        target == .function ? ["pg_temp", "trap", "pg_catalog"].contains(schema) : ["pg_temp", "trap", "c27"].contains(schema)
    }
    package static func planted(_ schema: String) -> Bool { schema == "trap" || schema == "pg_temp" }

    package var foundAt: Int? { order.firstIndex { holds($0) && !skips($0) } }
    package var found: String? { foundAt.map { order[$0] } }
}
