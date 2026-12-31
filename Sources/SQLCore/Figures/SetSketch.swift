/// The six set operations, by the number of copies of each value.
package struct BagSketch: Sendable {
    package enum Operation: String, CaseIterable, Sendable { case union = "UNION", intersect = "INTERSECT", except = "EXCEPT" }

    package let operation: Operation
    package let all: Bool

    package init(_ operation: Operation, all: Bool) {
        self.operation = operation
        self.all = all
    }

    package static let values: [Int?] = [1, 2, 3, nil]
    package static let left = [3, 1, 0, 2]
    package static let right = [2, 0, 1, 1]

    /// How many copies come out, with `m` on the left and `n` on the right.
    package func copies(_ m: Int, _ n: Int) -> Int {
        // Without ALL, each side loses its repeats before the calculation.
        let (m, n) = all ? (m, n) : (min(m, 1), min(n, 1))
        return switch operation {
        case .union: all ? m + n : max(m, n)
        case .intersect: min(m, n)
        case .except: max(m - n, 0)
        }
    }

    package var name: String { operation.rawValue + (all ? " ALL" : "") }
}

/// Five ways of writing "is in A and not in B", over the same lists.
package enum ExcludeSketch: String, CaseIterable, Sendable {
    case except = "EXCEPT", exceptAll = "EXCEPT ALL", notExists = "NOT EXISTS", leftJoin = "LEFT JOIN … IS NULL", notIn = "NOT IN"

    package static let left: [Int?] = [1, 1, 2, 4, nil]
    package static let right: [Int?] = [2, nil]

    /// The positions of `a` that come out in the result.
    package func kept(_ a: [Int?], _ b: [Int?]) -> [Int] {
        switch self {
        case .except:
            return a.indices.filter { !b.contains(a[$0]) && a.firstIndex(of: a[$0]) == $0 }
        case .exceptAll:
            var left = b
            return a.indices.filter { i in
                guard let hit = left.firstIndex(of: a[i]) else { return true }
                left.remove(at: hit)
                return false
            }
        case .notExists, .leftJoin:
            return a.indices.filter { i in !b.contains { Truth.compare($0, a[i], ==) == .yes } }
        case .notIn:
            return a.indices.filter { i in Truth.all(b.map { .compare(a[i], $0, !=) }) == .yes }
        }
    }
}

/// What changes from `products` to `products_v2`, and what each comparison method sees.
package enum DiffSketch {
    package enum Method: CaseIterable, Sendable { case old, new, both, byID, byName }
    package enum Change: Sendable { case inserted, removed, altered }

    package struct Version: Sendable, Equatable {
        package let id: Int, name: String
        /// The columns worth showing, with the text the server would give.
        package let shown: [String]
    }
    package struct Pair: Sendable {
        package let old: Version?, new: Version?
        package var change: Change { old == nil ? .inserted : new == nil ? .removed : .altered }
    }

    package static let old = [
        Version(id: 1, name: "Notebook Pro 14", shown: ["price 8999.00"]),
        Version(id: 4, name: "Mouse sem fio", shown: ["price 129.90", "stock 150"]),
        Version(id: 7, name: "Webcam Full HD", shown: ["active true"]),
        Version(id: 11, name: "Capa protetora", shown: ["tags {acessorio}"]),
        Version(id: 12, name: "Fone Bluetooth", shown: ["bateria_h NULL"]),
        Version(id: 14, name: "Fone com fio", shown: ["stock 0", "active false"]),
        Version(id: 27, name: "Duna", shown: ["price 89.90"]),
        Version(id: 33, name: "Tapete de yoga", shown: ["price 139.00"]),
    ]
    package static let new = [
        Version(id: 1, name: "Notebook Pro 14", shown: ["price 8499.00"]),
        Version(id: 4, name: "Mouse sem fio", shown: ["price 139.90", "stock 140"]),
        Version(id: 7, name: "Webcam Full HD", shown: ["active false"]),
        Version(id: 11, name: "Capa protetora", shown: ["tags {acessorio,viagem}"]),
        Version(id: 12, name: "Fone Bluetooth", shown: ["bateria_h 30"]),
        Version(id: 27, name: "Duna (edição de colecionador)", shown: ["price 129.90"]),
        Version(id: 35, name: "Mousepad estendido", shown: ["price 89.90"]),
        Version(id: 36, name: "Fone com fio", shown: ["stock 50", "active true"]),
    ]

    /// The `FULL JOIN` by the chosen key, in id order.
    package static func pairs(byName: Bool) -> [Pair] {
        let same = { (a: Version, b: Version) in byName ? a.name == b.name : a.id == b.id }
        let left = old.map { row in Pair(old: row, new: new.first { same(row, $0) }) }
        let right = new.filter { row in !old.contains { same($0, row) } }.map { Pair(old: nil, new: $0) }
        return (left + right).enumerated().sorted {
            let a = $0.element.old?.id ?? $0.element.new!.id, b = $1.element.old?.id ?? $1.element.new!.id
            return (a, $0.offset) < (b, $1.offset)
        }.map(\.element)
    }

    package static func count(_ method: Method) -> Int {
        switch method {
        case .old: old.count
        case .new: new.count
        case .both: old.count + new.count
        case .byID, .byName: pairs(byName: method == .byName).count
        }
    }
}
