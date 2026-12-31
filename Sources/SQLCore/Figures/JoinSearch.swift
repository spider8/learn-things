/// A programação dinâmica que escolhe a ordem dos joins: os melhores caminhos de um exemplo do capítulo 21
/// e o tamanho da busca conforme o número de tabelas e a forma do grafo.
public enum JoinSearch {
    public struct Path: Equatable, Sendable { public let cost: String, rows: Int }

    /// `order_items`, `orders` e `customers` com `state = 'AM'`, e os conjuntos feitos deles.
    public static let items = Path(cost: "10.00", rows: 600), orders = Path(cost: "4.40", rows: 240), customers = Path(cost: "1.38", rows: 1)
    public static let itemsOrders = Path(cost: "19.00", rows: 600), ordersCustomers = Path(cost: "6.51", rows: 8)
    /// As três tabelas, a partir de cada par.
    public static let fromOrdersCustomers = Path(cost: "10.21", rows: 20), fromItemsOrders = Path(cost: "22.18", rows: 20)

    /// Quem se liga a quem: todas com todas, ou cada uma só com a vizinha.
    public enum Shape: CaseIterable, Sendable { case complete, chain }

    public static let tables = 2...10

    /// Quantos conjuntos de `size` tabelas ligadas entre si existem entre `n`.
    public static func sets(_ n: Int, size: Int, _ shape: Shape) -> Int {
        switch shape {
        case .complete: (0..<size).reduce(1) { $0 * (n - $1) / ($1 + 1) }
        case .chain: n - size + 1
        }
    }

    /// Quantos pares de conjuntos o planner experimenta até ter as `n` tabelas.
    public static func pairs(_ n: Int, _ shape: Shape) -> Int {
        func power(_ base: Int, _ e: Int) -> Int { (0..<e).reduce(1) { value, _ in value * base } }
        return switch shape {
        case .complete: (power(3, n) - 2 * power(2, n) + 1) / 2
        case .chain: (n * n * n - n) / 6
        }
    }

    /// `Planning Time` em milissegundos, de 2 a 10 tabelas: mediana de 21 `EXPLAIN` seguidos na mesma conexão.
    public static func measured(_ n: Int, _ shape: Shape) -> Double {
        let times = switch shape {
        case .complete: [0.01, 0.02, 0.09, 0.11, 0.30, 0.88, 2.84, 8.54, 26.67]
        case .chain: [0.01, 0.01, 0.02, 0.03, 0.04, 0.06, 0.09, 0.11, 0.15]
        }
        return times[n - tables.lowerBound]
    }
}
