/// A virada de março para abril nos relatórios dos dois meses, com quatro formas de escrever o período (capítulo 13).
public struct MonthEdge: Sendable {
    public enum Form: CaseIterable, Sendable { case lastDay, lastSecond, nextMonth, halfOpen }

    public struct Order: Identifiable, Sendable {
        public let id: Int
        /// O número em `orders`, ou nulo num pedido imaginado para a figura.
        public let number: Int?
        public let instant: String
    }

    public static let orders = [
        Order(id: 0, number: 209, instant: "2025-03-31 11:13:00"),
        Order(id: 1, number: nil, instant: "2025-03-31 23:59:59.5"),
        Order(id: 2, number: nil, instant: "2025-04-01 00:00:00"),
        Order(id: 3, number: 150, instant: "2025-04-01 20:30:00"),
    ]

    public static func condition(_ form: Form, april: Bool = false) -> String {
        let (start, last, next) = april ? ("2025-04-01", "2025-04-30", "2025-05-01") : ("2025-03-01", "2025-03-31", "2025-04-01")
        return switch form {
        case .lastDay: "created_at BETWEEN '\(start)' AND '\(last)'"
        case .lastSecond: "created_at BETWEEN '\(start)'\n  AND '\(last) 23:59:59'"
        case .nextMonth: "created_at BETWEEN '\(start)' AND '\(next)'"
        case .halfOpen: "created_at >= '\(start)'\n  AND created_at < '\(next)'"
        }
    }

    /// Os instantes têm a mesma forma, e a ordem do texto é a do tempo.
    public static func inMarch(_ order: Order, _ form: Form) -> Bool {
        switch form {
        case .lastDay: order.instant <= "2025-03-31 00:00:00"
        case .lastSecond: order.instant <= "2025-03-31 23:59:59"
        case .nextMonth: order.instant <= "2025-04-01 00:00:00"
        case .halfOpen: order.instant < "2025-04-01 00:00:00"
        }
    }

    public static func inApril(_ order: Order) -> Bool { order.instant >= "2025-04-01 00:00:00" }

    /// Os pedidos de março que o relatório conta na tabela de verdade. Os de março são 21.
    public static func counted(_ form: Form) -> Int { form == .lastDay ? 20 : 21 }
}
