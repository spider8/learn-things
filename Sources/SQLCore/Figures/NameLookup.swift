/// Um nome sem schema dentro de uma função `SECURITY DEFINER`, e a pilha de schemas em que ele é procurado.
package struct NameLookup: Hashable, Sendable {
    package enum Target: CaseIterable, Sendable { case function, table }
    package enum Caller: CaseIterable, Sendable {
        case usual, trapFirst, trapOnly
        package var path: [String] {
            switch self {
            case .usual: ["c27"]
            case .trapFirst: ["armadilha", "pg_catalog", "c27"]
            case .trapOnly: ["armadilha", "c27"]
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

    /// Os schemas na ordem da busca. `pg_temp` e `pg_catalog` vão para o topo quando ninguém os cita.
    package var order: [String] {
        (written.contains("pg_temp") ? [] : ["pg_temp"]) + (written.contains("pg_catalog") ? [] : ["pg_catalog"]) + written
    }

    /// Para funções e operadores, o PostgreSQL pula o schema temporário.
    package func skips(_ schema: String) -> Bool { target == .function && schema == "pg_temp" }

    package func holds(_ schema: String) -> Bool {
        target == .function ? ["pg_temp", "armadilha", "pg_catalog"].contains(schema) : ["pg_temp", "armadilha", "c27"].contains(schema)
    }
    package static func planted(_ schema: String) -> Bool { schema == "armadilha" || schema == "pg_temp" }

    package var foundAt: Int? { order.firstIndex { holds($0) && !skips($0) } }
    package var found: String? { foundAt.map { order[$0] } }
}
