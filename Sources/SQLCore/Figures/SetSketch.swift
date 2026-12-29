/// As seis operações de conjunto, pela contagem de cópias de cada valor.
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

    /// Quantas cópias saem, com `m` à esquerda e `n` à direita.
    package func copies(_ m: Int, _ n: Int) -> Int {
        // Sem ALL, cada lado perde as repetições antes da conta.
        let (m, n) = all ? (m, n) : (min(m, 1), min(n, 1))
        return switch operation {
        case .union: all ? m + n : max(m, n)
        case .intersect: min(m, n)
        case .except: max(m - n, 0)
        }
    }

    package var name: String { operation.rawValue + (all ? " ALL" : "") }
}

/// Cinco jeitos de escrever "está em A e não em B", sobre as mesmas listas.
package enum ExcludeSketch: String, CaseIterable, Sendable {
    case except = "EXCEPT", exceptAll = "EXCEPT ALL", notExists = "NOT EXISTS", leftJoin = "LEFT JOIN … IS NULL", notIn = "NOT IN"

    package static let left: [Int?] = [1, 1, 2, 4, nil]
    package static let right: [Int?] = [2, nil]

    /// As posições de `a` que saem no resultado.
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

/// O que muda de `produtos` para `produtos_v2`, e o que cada método de comparação enxerga.
package enum DiffSketch {
    package enum Method: CaseIterable, Sendable { case old, new, both, byID, byName }
    package enum Change: Sendable { case inserted, removed, altered }

    package struct Version: Sendable, Equatable {
        package let id: Int, name: String
        /// As colunas que valem a pena mostrar, com o texto que o servidor daria.
        package let shown: [String]
    }
    package struct Pair: Sendable {
        package let old: Version?, new: Version?
        package var change: Change { old == nil ? .inserted : new == nil ? .removed : .altered }
    }

    package static let old = [
        Version(id: 1, name: "Notebook Pro 14", shown: ["preco 8999.00"]),
        Version(id: 4, name: "Mouse sem fio", shown: ["preco 129.90", "estoque 150"]),
        Version(id: 7, name: "Webcam Full HD", shown: ["ativo true"]),
        Version(id: 11, name: "Capa protetora", shown: ["tags {acessorio}"]),
        Version(id: 12, name: "Fone Bluetooth", shown: ["bateria_h NULL"]),
        Version(id: 14, name: "Fone com fio", shown: ["estoque 0", "ativo false"]),
        Version(id: 27, name: "Duna", shown: ["preco 89.90"]),
        Version(id: 33, name: "Tapete de yoga", shown: ["preco 139.00"]),
    ]
    package static let new = [
        Version(id: 1, name: "Notebook Pro 14", shown: ["preco 8499.00"]),
        Version(id: 4, name: "Mouse sem fio", shown: ["preco 139.90", "estoque 140"]),
        Version(id: 7, name: "Webcam Full HD", shown: ["ativo false"]),
        Version(id: 11, name: "Capa protetora", shown: ["tags {acessorio,viagem}"]),
        Version(id: 12, name: "Fone Bluetooth", shown: ["bateria_h 30"]),
        Version(id: 27, name: "Duna (edição de colecionador)", shown: ["preco 129.90"]),
        Version(id: 35, name: "Mousepad estendido", shown: ["preco 89.90"]),
        Version(id: 36, name: "Fone com fio", shown: ["estoque 50", "ativo true"]),
    ]

    /// O `FULL JOIN` pela chave escolhida, na ordem do id.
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
