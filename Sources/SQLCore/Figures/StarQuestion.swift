/// Uma pergunta ao star schema do capítulo 32: por que agrupar e o que contar.
package struct StarQuestion: Hashable, Sendable {
    package enum Dimension: CaseIterable, Sendable {
        case date, product, customer
        package var table: String {
            switch self {
            case .date: "dim_data"
            case .product: "dim_produto"
            case .customer: "dim_cliente"
            }
        }
        package var attribute: String {
            switch self {
            case .date: "trimestre"
            case .product: "categoria_raiz"
            case .customer: "regiao"
            }
        }
        package var key: String {
            switch self {
            case .date: "data_key"
            case .product: "produto_key"
            case .customer: "cliente_key"
            }
        }
    }
    package enum Measure: CaseIterable, Sendable {
        case items, orders, revenue
        package var sql: String {
            switch self {
            case .items: "count(*)"
            case .orders: "count(DISTINCT pedido_id)"
            case .revenue: "sum(receita)"
            }
        }
    }

    package static let items = 573, orders = 230

    package var by: Set<Dimension> = [.date]
    package var measure = Measure.items

    package init() {}

    package var dimensions: [Dimension] { Dimension.allCases.filter(by.contains) }

    package var sql: String {
        let columns = dimensions.map(\.attribute)
        return (["SELECT \((columns + [measure.sql]).joined(separator: ", "))", "FROM fato_vendas"]
            + dimensions.map { "JOIN \($0.table) USING (\($0.key))" }
            + (columns.isEmpty ? [] : ["GROUP BY \(columns.joined(separator: ", "))"])).joined(separator: "\n")
    }

    package var resultRows: Int {
        switch (by.contains(.date), by.contains(.product), by.contains(.customer)) {
        case (false, false, false): 1
        case (true, false, false), (false, true, false): 4
        case (false, false, true): 6
        case (true, true, false): 16
        case (true, false, true): 23
        case (false, true, true): 24
        case (true, true, true): 88
        }
    }
}
