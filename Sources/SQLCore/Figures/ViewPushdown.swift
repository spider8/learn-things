/// Um filtro de fora de uma view: até onde ele desce, e quantas linhas a tabela `vendas` entrega. Medido no capítulo 26.
package enum ViewPushdown: CaseIterable, Sendable {
    case join, groupKey, groupTotal, windowKey, windowDate, distinctOn, limit

    package static let tableRows = 80_000

    package var view: String {
        switch self {
        case .join: "SELECT v.id, v.cliente_id, v.valor, p.nome FROM c26.vendas v JOIN produtos p ON p.id = v.produto_id"
        case .groupKey, .groupTotal: "SELECT cliente_id, count(*) AS vendas, sum(valor) AS total FROM c26.vendas GROUP BY cliente_id"
        case .windowKey, .windowDate:
            "SELECT id, cliente_id, vendido_em, row_number() OVER (PARTITION BY cliente_id ORDER BY vendido_em DESC, id DESC) AS recencia FROM c26.vendas"
        case .distinctOn: "SELECT DISTINCT ON (cliente_id) cliente_id, loja, vendido_em FROM c26.vendas ORDER BY cliente_id, vendido_em DESC, id DESC"
        case .limit: "SELECT * FROM c26.vendas ORDER BY vendido_em DESC LIMIT 1000"
        }
    }

    /// O operador da view, como aparece na figura.
    package var operation: String {
        switch self {
        case .join: "JOIN produtos"
        case .groupKey, .groupTotal: "GROUP BY cliente_id"
        case .windowKey, .windowDate: "PARTITION BY cliente_id"
        case .distinctOn: "DISTINCT ON (cliente_id)"
        case .limit: "ORDER BY … LIMIT 1000"
        }
    }

    package var filter: String {
        switch self {
        case .join, .groupKey, .windowKey, .limit: "cliente_id = 42"
        case .groupTotal: "total > 9000"
        case .windowDate: "vendido_em >= '2025-12-25'"
        case .distinctOn: "loja = 3"
        }
    }

    package var goesDown: Bool { self == .join || self == .groupKey || self == .windowKey }

    package var rowsRead: Int { goesDown ? 16 : self == .limit ? 1_000 : Self.tableRows }

    /// As linhas que saem do operador da view.
    package var rowsComputed: Int {
        switch self {
        case .join, .windowKey: 16
        case .groupKey: 1
        case .groupTotal, .distinctOn: 5_000
        case .windowDate: Self.tableRows
        case .limit: 1_000
        }
    }

    package var rowsOut: Int {
        switch self {
        case .join, .windowKey: 16
        case .groupKey: 1
        case .groupTotal, .limit: 0
        case .windowDate: 1_533
        case .distinctOn: 255
        }
    }
}
