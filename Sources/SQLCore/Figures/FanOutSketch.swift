/// A parent with two independent children, joined in the same query: each parent row repeats once
/// per row of the first child, and the value of the second goes along.
package struct FanOutSketch: Sendable {
    package struct Parent: Identifiable, Sendable {
        package let id: Int
        /// The rows of the child that is many per parent.
        package let many: [String]
        /// The value of the child that is one per parent, in cents.
        package let value: Int

        package init(id: Int, many: [String], value: Int) {
            self.id = id
            self.many = many
            self.value = value
        }
    }

    package enum Way: String, CaseIterable, Sendable { case joinAll, aggregateFirst, distinct }

    package let parents: [Parent]

    package init(parents: [Parent]) { self.parents = parents }

    /// The values that reach the aggregate function.
    package func values(_ way: Way) -> [Int] {
        switch way {
        case .joinAll: parents.flatMap { Array(repeating: $0.value, count: $0.many.count) }
        case .aggregateFirst: parents.map(\.value)
        case .distinct: Array(Set(parents.map(\.value))).sorted()
        }
    }

    package func sum(_ way: Way) -> Int { values(way).reduce(0, +) }
    package func average(_ way: Way) -> Double { Double(sum(way)) / Double(values(way).count) }

    // MARK: Three of Ana's orders, with product names shortened

    package static let ana = [
        Parent(id: 18, many: ["Notebook", "Smartphone A5", "Panelas"], value: 1_246_714),
        Parent(id: 57, many: ["Smartphone S10", "Air fryer 5L"], value: 496_516),
        Parent(id: 96, many: ["Fone com fio"], value: 8_810),
    ]
    /// Made up: another order, with one item, paid with the same amount as 96.
    package static let twin = Parent(id: 241, many: ["Fone com fio"], value: 8_810)
}
