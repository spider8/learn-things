/// A dimensão de clientes do capítulo 32, com o cliente 4 e os pedidos dele. Os dias contam desde 1º de janeiro de 2025.
package struct CustomerVersions: Hashable, Sendable {
    package struct Order: Hashable, Sendable {
        package let id: Int, day: Int, cents: Int
    }
    package enum Kind: CaseIterable, Sendable { case overwrite, versioned }
    package enum Defect: CaseIterable, Sendable { case none, overlap, gap }

    package static let orders: [Order] = [
        (228, 64, 84_506), (189, 77, 555_871), (210, 126, 258_194), (171, 139, 317_304), (132, 152, 182_304),
        (93, 165, 71_839), (54, 178, 176_530), (75, 227, 87_350), (36, 240, 235_102),
    ].map { Order(id: $0.0, day: $0.1, cents: $0.2) }

    /// 15 de maio, na base; as outras são as emendas que o aluno pode escolher.
    package static let moves = [59, 100, 134, 158, 200]
    /// Os dias de sobra ou de falta nos defeitos.
    package static let slip = 30

    package var kind = Kind.versioned
    package var move = 134
    package var defect = Defect.none

    package init() {}

    /// Até que dia vale a versão de MG, e a partir de qual vale a de SP.
    package var firstEnds: Int { defect == .overlap ? move - 1 + Self.slip : move - 1 }
    package var secondStarts: Int { defect == .gap ? move + Self.slip : move }

    package func states(of order: Order) -> [String] {
        kind == .overwrite ? ["SP"] : (order.day <= firstEnds ? ["MG"] : []) + (order.day >= secondStarts ? ["SP"] : [])
    }

    package func revenue(_ state: String) -> Int { Self.orders.reduce(0) { $0 + (states(of: $1).contains(state) ? $1.cents : 0) } }
    package static let total = orders.reduce(0) { $0 + $1.cents }
}
