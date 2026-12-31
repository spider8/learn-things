/// The three logical values of SQL. NULL means "could be TRUE or FALSE, I don't know".
package enum Truth: String, CaseIterable, Sendable {
    case yes = "TRUE", no = "FALSE", unknown = "NULL"

    package init(_ value: Bool?) { self = value.map { $0 ? .yes : .no } ?? .unknown }

    /// What it could actually be.
    package var worlds: [Bool] { self == .unknown ? [true, false] : [self == .yes] }

    /// A comparison is only known when both sides are.
    package static func compare(_ a: Int?, _ b: Int?, _ test: (Int, Int) -> Bool) -> Truth {
        guard let a, let b else { return .unknown }
        return Truth(test(a, b))
    }

    /// The `AND` of several conditions: one FALSE decides; without it, one NULL prevents TRUE.
    package static func all(_ values: [Truth]) -> Truth { values.contains(.no) ? .no : values.contains(.unknown) ? .unknown : .yes }

    package var isAdmittedByWhere: Bool { self == .yes }
    package var isAdmittedByCheck: Bool { self != .no }
}

/// `AND`, `OR`, and `NOT` across the possible worlds: replace each NULL with the two values it could have.
package struct TruthSketch: Sendable {
    package enum Operation: String, CaseIterable, Sendable { case and = "AND", or = "OR", not = "NOT" }
    package struct World: Hashable, Sendable { package let a: Bool, b: Bool, result: Bool }

    package let operation: Operation
    package let a: Truth
    package let b: Truth

    package init(_ operation: Operation, _ a: Truth, _ b: Truth) {
        self.operation = operation
        self.a = a
        self.b = b
    }

    package var worlds: [World] {
        a.worlds.flatMap { x in
            (operation == .not ? [true] : b.worlds).map { y in
                let result = switch operation {
                case .and: x && y
                case .or: x || y
                case .not: !x
                }
                return World(a: x, b: y, result: result)
            }
        }
    }

    package var result: Truth {
        let results = Set(worlds.map(\.result))
        return Truth(results.count == 1 ? results.first : nil)
    }
}

/// "Who is not in the list", in both spellings: what each one does with a NULL in the subquery.
package struct AbsenceSketch: Sendable {
    package enum Way: String, CaseIterable, Sendable { case notIn = "NOT IN", notExists = "NOT EXISTS" }

    package let way: Way
    /// What the subquery returns, in row order.
    package let list: [Int?]

    package init(_ way: Way, list: [Int?]) {
        self.way = way
        self.list = list
    }

    /// One result per row of the subquery: `id <> value` in `NOT IN`, `value = id` in `NOT EXISTS`.
    package func tests(_ id: Int) -> [Truth] {
        list.map { way == .notIn ? .compare(id, $0, !=) : .compare($0, id, ==) }
    }

    /// How many rows the spelling gets to look at: `EXISTS` stops at the first that matches.
    package func looked(_ id: Int) -> Int {
        guard way == .notExists, let hit = tests(id).firstIndex(of: .yes) else { return list.count }
        return hit + 1
    }

    package func result(_ id: Int) -> Truth {
        way == .notIn ? .all(tests(id)) : Truth(!tests(id).contains(.yes))
    }

    /// Who referred each of the first five customers of the store.
    package static let customers: [(id: Int, name: String, referredBy: Int?)] = [
        (1, "Ana", nil), (2, "Bruno", 1), (3, "Carla", 1), (4, "Diego", 2), (5, "Elisa", nil),
    ]
}

/// Relational division: the customers who bought all the required books.
package struct DivisionSketch: Sendable {
    package let required: [Int]

    package init(required: [Int]) { self.required = required }

    /// Double `NOT EXISTS`: is any missing? With nothing required, nobody is missing anything.
    package func lacksNone(_ bought: Set<Int>) -> Bool { required.allSatisfy(bought.contains) }
    /// Counting: the `JOIN` with the required ones needs a row for the customer to form a group.
    package func countMatches(_ bought: Set<Int>) -> Bool {
        let count = required.filter(bought.contains).count
        return count > 0 && count == required.count
    }
    /// What the double negation searches for, up to the first one that is missing.
    package func walk(_ bought: Set<Int>) -> [Int] {
        guard let gap = required.firstIndex(where: { !bought.contains($0) }) else { return required }
        return Array(required[...gap])
    }

    package static let books: [(id: Int, name: String)] = [(27, "Duna"), (28, "Fundação"), (29, "Neuromancer")]
    package static let buyers: [(id: Int, name: String, bought: Set<Int>)] = [
        (1, "Ana", [28, 29]), (2, "Bruno", []), (3, "Carla", [27, 28]), (4, "Diego", [29]), (5, "Elisa", [27, 28, 29]), (27, "Alice", [27, 28, 29]),
    ]
}
