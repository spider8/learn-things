/// A question to the star schema of chapter 32: what to group by and what to count.
package struct StarQuestion: Hashable, Sendable {
    package enum Dimension: CaseIterable, Sendable {
        case date, product, customer
        package var table: String {
            switch self {
            case .date: "dim_date"
            case .product: "dim_product"
            case .customer: "dim_customer"
            }
        }
        package var attribute: String {
            switch self {
            case .date: "quarter"
            case .product: "root_category"
            case .customer: "region"
            }
        }
        package var key: String {
            switch self {
            case .date: "date_key"
            case .product: "product_key"
            case .customer: "customer_key"
            }
        }
    }
    package enum Measure: CaseIterable, Sendable {
        case items, orders, revenue
        package var sql: String {
            switch self {
            case .items: "count(*)"
            case .orders: "count(DISTINCT order_id)"
            case .revenue: "sum(revenue)"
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
        return (["SELECT \((columns + [measure.sql]).joined(separator: ", "))", "FROM fact_sales"]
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
