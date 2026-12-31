/// The customer dimension of chapter 32, with customer 4 and their orders. Days count from January 1, 2025.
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

    /// May 15, in the database; the others are the seams the learner can choose.
    package static let moves = [59, 100, 134, 158, 200]
    /// The days of excess or shortfall in the defects.
    package static let slip = 30

    package var kind = Kind.versioned
    package var move = 134
    package var defect = Defect.none

    package init() {}

    /// Until which day the MG version applies, and from which day the SP one does.
    package var firstEnds: Int { defect == .overlap ? move - 1 + Self.slip : move - 1 }
    package var secondStarts: Int { defect == .gap ? move + Self.slip : move }

    package func states(of order: Order) -> [String] {
        kind == .overwrite ? ["SP"] : (order.day <= firstEnds ? ["MG"] : []) + (order.day >= secondStarts ? ["SP"] : [])
    }

    package func revenue(_ state: String) -> Int { Self.orders.reduce(0) { $0 + (states(of: $1).contains(state) ? $1.cents : 0) } }
    package static let total = orders.reduce(0) { $0 + $1.cents }
}
