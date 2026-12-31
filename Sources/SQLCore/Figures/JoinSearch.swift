/// The dynamic programming that chooses the join order: the best paths of an example from chapter
/// 21 and the size of the search by the number of tables and the shape of the graph.
public enum JoinSearch {
    public struct Path: Equatable, Sendable { public let cost: String, rows: Int }

    /// `order_items`, `orders`, and `customers` with `state = 'AM'`, and the sets made from them.
    public static let items = Path(cost: "10.00", rows: 600), orders = Path(cost: "4.40", rows: 240), customers = Path(cost: "1.38", rows: 1)
    public static let itemsOrders = Path(cost: "19.00", rows: 600), ordersCustomers = Path(cost: "6.51", rows: 8)
    /// The three tables, starting from each pair.
    public static let fromOrdersCustomers = Path(cost: "10.21", rows: 20), fromItemsOrders = Path(cost: "22.18", rows: 20)

    /// Who connects to whom: all with all, or each one only with its neighbor.
    public enum Shape: CaseIterable, Sendable { case complete, chain }

    public static let tables = 2...10

    /// How many sets of `size` interconnected tables exist among `n`.
    public static func sets(_ n: Int, size: Int, _ shape: Shape) -> Int {
        switch shape {
        case .complete: (0..<size).reduce(1) { $0 * (n - $1) / ($1 + 1) }
        case .chain: n - size + 1
        }
    }

    /// How many pairs of sets the planner tries until it has all `n` tables.
    public static func pairs(_ n: Int, _ shape: Shape) -> Int {
        func power(_ base: Int, _ e: Int) -> Int { (0..<e).reduce(1) { value, _ in value * base } }
        return switch shape {
        case .complete: (power(3, n) - 2 * power(2, n) + 1) / 2
        case .chain: (n * n * n - n) / 6
        }
    }

    /// `Planning Time` in milliseconds, from 2 to 10 tables: median of 21 consecutive `EXPLAIN`
    /// runs on the same connection.
    public static func measured(_ n: Int, _ shape: Shape) -> Double {
        let times = switch shape {
        case .complete: [0.01, 0.02, 0.09, 0.11, 0.30, 0.88, 2.84, 8.54, 26.67]
        case .chain: [0.01, 0.01, 0.02, 0.03, 0.04, 0.06, 0.09, 0.11, 0.15]
        }
        return times[n - tables.lowerBound]
    }
}
