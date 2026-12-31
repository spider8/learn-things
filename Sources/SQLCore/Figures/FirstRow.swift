/// Quanto cada plano da `ord` lê até soltar a primeira linha. Medido com `EXPLAIN (ANALYZE, BUFFERS)` e `LIMIT 1`, com o cache quente.
package enum FirstRow: CaseIterable, Sendable {
    case index, incremental, loop, aggregate, sort

    package static let tableRows = 200_000

    package var sql: String {
        switch self {
        case .index: "SELECT * FROM ord ORDER BY id LIMIT 1"
        case .incremental: "SELECT * FROM ord ORDER BY cust_id, value LIMIT 1"
        case .loop: "SELECT p.id, c.name FROM ord p JOIN cust c ON c.id = p.cust_id WHERE c.segment = 'premium' LIMIT 1"
        case .aggregate: "SELECT created, count(*) FROM ord GROUP BY created LIMIT 1"
        case .sort: "SELECT * FROM ord ORDER BY value LIMIT 1"
        }
    }
    /// De cima para baixo; o nó que acumula vem marcado.
    package var nodes: [(name: String, holds: Bool)] {
        switch self {
        case .index: [("Limit", false), ("Index Scan", false)]
        case .incremental: [("Limit", false), ("Incremental Sort", true), ("Index Scan", false)]
        case .loop: [("Limit", false), ("Nested Loop", false), ("Seq Scan", false)]
        case .aggregate: [("Limit", false), ("HashAggregate", true), ("Seq Scan", false)]
        case .sort: [("Limit", false), ("Sort", true), ("Seq Scan", false)]
        }
    }
    package var rowsRead: Int {
        switch self {
        case .index: 1
        case .incremental: 13
        case .loop: 11
        case .aggregate, .sort: Self.tableRows
        }
    }
    package var pages: Int {
        switch self {
        case .index: 4
        case .incremental: 15
        case .loop: 5
        case .aggregate, .sort: 1_274
        }
    }
}
