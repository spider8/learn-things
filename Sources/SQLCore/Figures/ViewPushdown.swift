/// A filter from outside a view: how far down it goes, and how many rows the `sales` table returns.
/// Measured in chapter 26.
package enum ViewPushdown: CaseIterable, Sendable {
    case join, groupKey, groupTotal, windowKey, windowDate, distinctOn, limit

    package static let tableRows = 80_000

    package var view: String {
        switch self {
        case .join: "SELECT v.id, v.customer_id, v.value, p.name FROM c26.sales v JOIN products p ON p.id = v.product_id"
        case .groupKey, .groupTotal: "SELECT customer_id, count(*) AS sales, sum(value) AS total FROM c26.sales GROUP BY customer_id"
        case .windowKey, .windowDate:
            "SELECT id, customer_id, sold_at, row_number() OVER (PARTITION BY customer_id ORDER BY sold_at DESC, id DESC) AS recency FROM c26.sales"
        case .distinctOn: "SELECT DISTINCT ON (customer_id) customer_id, store, sold_at FROM c26.sales ORDER BY customer_id, sold_at DESC, id DESC"
        case .limit: "SELECT * FROM c26.sales ORDER BY sold_at DESC LIMIT 1000"
        }
    }

    /// The view's operator, as it appears in the figure.
    package var operation: String {
        switch self {
        case .join: "JOIN products"
        case .groupKey, .groupTotal: "GROUP BY customer_id"
        case .windowKey, .windowDate: "PARTITION BY customer_id"
        case .distinctOn: "DISTINCT ON (customer_id)"
        case .limit: "ORDER BY … LIMIT 1000"
        }
    }

    package var filter: String {
        switch self {
        case .join, .groupKey, .windowKey, .limit: "customer_id = 42"
        case .groupTotal: "total > 9000"
        case .windowDate: "sold_at >= '2025-12-25'"
        case .distinctOn: "store = 3"
        }
    }

    package var goesDown: Bool { self == .join || self == .groupKey || self == .windowKey }

    package var rowsRead: Int { goesDown ? 16 : self == .limit ? 1_000 : Self.tableRows }

    /// The rows that come out of the view's operator.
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
