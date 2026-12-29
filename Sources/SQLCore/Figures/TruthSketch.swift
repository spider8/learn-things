/// Os três valores lógicos do SQL. NULL quer dizer "pode ser TRUE ou FALSE, não sei".
package enum Truth: String, CaseIterable, Sendable {
    case yes = "TRUE", no = "FALSE", unknown = "NULL"

    package init(_ value: Bool?) { self = value.map { $0 ? .yes : .no } ?? .unknown }

    /// O que ele poderia ser de verdade.
    package var worlds: [Bool] { self == .unknown ? [true, false] : [self == .yes] }

    /// Uma comparação só é conhecida quando os dois lados são.
    package static func compare(_ a: Int?, _ b: Int?, _ test: (Int, Int) -> Bool) -> Truth {
        guard let a, let b else { return .unknown }
        return Truth(test(a, b))
    }

    /// O `AND` de várias condições: um FALSE decide; sem ele, um NULL impede o TRUE.
    package static func all(_ values: [Truth]) -> Truth { values.contains(.no) ? .no : values.contains(.unknown) ? .unknown : .yes }

    package var isAdmittedByWhere: Bool { self == .yes }
    package var isAdmittedByCheck: Bool { self != .no }
}

/// `AND`, `OR` e `NOT` pelos mundos possíveis: troque cada NULL pelos dois valores que ele poderia ter.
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

/// "Quem não está na lista", pelas duas grafias: o que cada uma faz com um NULL na subconsulta.
package struct AbsenceSketch: Sendable {
    package enum Way: String, CaseIterable, Sendable { case notIn = "NOT IN", notExists = "NOT EXISTS" }

    package let way: Way
    /// O que a subconsulta devolve, na ordem das linhas.
    package let list: [Int?]

    package init(_ way: Way, list: [Int?]) {
        self.way = way
        self.list = list
    }

    /// Um resultado por linha da subconsulta: `id <> valor` no `NOT IN`, `valor = id` no `NOT EXISTS`.
    package func tests(_ id: Int) -> [Truth] {
        list.map { way == .notIn ? .compare(id, $0, !=) : .compare($0, id, ==) }
    }

    /// Quantas linhas a grafia chega a olhar: o `EXISTS` para na primeira que casa.
    package func looked(_ id: Int) -> Int {
        guard way == .notExists, let hit = tests(id).firstIndex(of: .yes) else { return list.count }
        return hit + 1
    }

    package func result(_ id: Int) -> Truth {
        way == .notIn ? .all(tests(id)) : Truth(!tests(id).contains(.yes))
    }

    /// Quem indicou cada um dos cinco primeiros clientes da loja.
    package static let customers: [(id: Int, name: String, referredBy: Int?)] = [
        (1, "Ana", nil), (2, "Bruno", 1), (3, "Carla", 1), (4, "Diego", 2), (5, "Elisa", nil),
    ]
}

/// A divisão relacional: os clientes que compraram todos os livros exigidos.
package struct DivisionSketch: Sendable {
    package let required: [Int]

    package init(required: [Int]) { self.required = required }

    /// `NOT EXISTS` duplo: falta algum? Sem nada exigido, não falta nada a ninguém.
    package func lacksNone(_ bought: Set<Int>) -> Bool { required.allSatisfy(bought.contains) }
    /// Contagem: o `JOIN` com os exigidos precisa ter uma linha para o cliente formar grupo.
    package func countMatches(_ bought: Set<Int>) -> Bool {
        let count = required.filter(bought.contains).count
        return count > 0 && count == required.count
    }
    /// O que a dupla negação procura, até o primeiro que falta.
    package func walk(_ bought: Set<Int>) -> [Int] {
        guard let gap = required.firstIndex(where: { !bought.contains($0) }) else { return required }
        return Array(required[...gap])
    }

    package static let books: [(id: Int, name: String)] = [(27, "Duna"), (28, "Fundação"), (29, "Neuromancer")]
    package static let buyers: [(id: Int, name: String, bought: Set<Int>)] = [
        (1, "Ana", [28, 29]), (2, "Bruno", []), (3, "Carla", [27, 28]), (4, "Diego", [29]), (5, "Elisa", [27, 28, 29]), (27, "Alice", [27, 28, 29]),
    ]
}
