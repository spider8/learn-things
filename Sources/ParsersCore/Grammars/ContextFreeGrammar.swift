import Foundation
import LearnCore

/// Uma gramática livre de contexto em produções simples, a matéria-prima dos algoritmos de tabela:
/// FIRST e FOLLOW, LL(1), os autômatos LR e as derivações. A EBNF que o aluno escreve é outro tipo
/// (`EBNF`); aqui não há repetição nem opcional.
public struct ContextFreeGrammar: Sendable, Hashable {
    public let rules: [ProductionRule]
    public let start: String
    /// Na ordem em que as regras os definem.
    public let nonterminals: [String]
    /// Na ordem em que aparecem.
    public let terminals: [String]

    public init(rules: [ProductionRule], start: String? = nil) {
        self.rules = rules
        self.start = start ?? rules[0].lhs
        var defined: [String] = [], seen: [String] = []
        for rule in rules where !defined.contains(rule.lhs) { defined.append(rule.lhs) }
        for symbol in rules.flatMap(\.rhs) where !defined.contains(symbol) && !seen.contains(symbol) { seen.append(symbol) }
        nonterminals = defined
        terminals = seen
    }

    /// Uma regra por linha, `E : E + T | T`, com os símbolos separados por espaço e a alternativa vazia
    /// em branco. Só para as gramáticas escritas no código do curso.
    public init(_ source: String) {
        self.init(rules: source.split(separator: "\n").flatMap { line -> [ProductionRule] in
            let sides = line.split(separator: ":", maxSplits: 1)
            let lhs = sides[0].trimmingCharacters(in: .whitespaces)
            return sides[1].split(separator: "|", omittingEmptySubsequences: false).map {
                ProductionRule(lhs: lhs, rhs: $0.split(separator: " ").map(String.init))
            }
        })
    }

    public func isNonterminal(_ symbol: String) -> Bool { nonterminals.contains(symbol) }

    public func alternatives(of nonterminal: String) -> [Int] { rules.indices.filter { rules[$0].lhs == nonterminal } }

    /// A mesma gramática com `S' → S` na frente, para o autômato ter um só ponto de chegada.
    public var augmented: ContextFreeGrammar {
        ContextFreeGrammar(rules: [ProductionRule(lhs: "S'", rhs: [start])] + rules)
    }
}

extension ProductionRule {
    public init(lhs: String, rhs: [String]) {
        self.init(lhs: lhs, rhs: rhs, text: "\(lhs) → \(rhs.isEmpty ? "ε" : rhs.joined(separator: " "))")
    }
}

// MARK: As gramáticas dos capítulos

extension ContextFreeGrammar {
    /// A de sempre: precedência em camadas e recursão à esquerda.
    public static let expression = ContextFreeGrammar("""
    E : E + T | T
    T : T * F | F
    F : ( E ) | num
    """)
    /// A mesma linguagem sem recursão à esquerda, como o LL(1) pede.
    public static let rightRecursiveExpression = expression.removingLeftRecursion()
    /// Curta e ambígua: a precedência vem de fora.
    public static let ambiguousExpression = ContextFreeGrammar("E : E + E | E * E | num")
    public static let list = ContextFreeGrammar("""
    L : [ I ]
    I : n M |
    M : , n M |
    """)
    /// O else pendente já fatorado: `R` é o resto depois do comando de dentro.
    public static let danglingElse = ContextFreeGrammar("""
    S : if b S R | x
    R : else S |
    """)
    public static let commonPrefix = ContextFreeGrammar("C : id = n | id ( ) | id")
    /// Atribuição com ponteiro: LALR(1), mas não SLR(1).
    public static let pointerAssignment = ContextFreeGrammar("""
    S : L = R | R
    L : * R | id
    R : L
    """)
    /// LR(1), mas não LALR(1).
    public static let mergeSensitive = ContextFreeGrammar("""
    S : a A d | b B d | a B e | b A e
    A : c
    B : c
    """)
    /// Uma fila de `a` que só se explica pela última letra: LR(1), e LL(k) para nenhum k.
    public static let decidedAtTheEnd = ContextFreeGrammar("""
    S : A c | B d
    A : a A | a
    B : a B | a
    """)
}

// MARK: Transformações para o LL(1)

extension ContextFreeGrammar {
    /// A gramática equivalente sem recursão à esquerda. Os não-terminais entram em ordem; em cada um, as
    /// regras que começam por um anterior são trocadas pelas dele, e o que sobra de recursão direta
    /// `A → A α | β` vira `A → β A'` e `A' → α A' | ε`. Supõe que não há ciclo nem regra vazia na entrada.
    public func removingLeftRecursion() -> ContextFreeGrammar {
        var bodies: [String: [[String]]] = [:]
        for name in nonterminals { bodies[name] = alternatives(of: name).map { rules[$0].rhs } }
        var order: [String] = []
        for (i, name) in nonterminals.enumerated() {
            for earlier in nonterminals[..<i] {
                bodies[name] = bodies[name]!.flatMap { body in
                    body.first == earlier ? bodies[earlier]!.map { $0 + body.dropFirst() } : [body]
                }
            }
            order.append(name)
            let recursive = bodies[name]!.filter { $0.first == name }
            guard !recursive.isEmpty else { continue }
            let rest = name + "'"
            bodies[rest] = recursive.map { Array($0.dropFirst()) + [rest] } + [[]]
            bodies[name] = bodies[name]!.filter { $0.first != name }.map { $0 + [rest] }
            order.append(rest)
        }
        return ContextFreeGrammar(rules: order.flatMap { name in bodies[name]!.map { ProductionRule(lhs: name, rhs: $0) } }, start: start)
    }

    /// As alternativas que começam igual viram uma só, e a escolha passa para um não-terminal novo.
    public func leftFactored() -> ContextFreeGrammar {
        var names = nonterminals
        var bodies: [String: [[String]]] = [:]
        for name in names { bodies[name] = alternatives(of: name).map { rules[$0].rhs } }
        var i = 0
        while i < names.count {
            let name = names[i]
            let groups = Dictionary(grouping: bodies[name]!.filter { !$0.isEmpty }, by: \.first!)
            if let shared = bodies[name]!.lazy.compactMap(\.first).first(where: { groups[$0]!.count > 1 }) {
                let group = groups[shared]!
                var length = 1
                while group.allSatisfy({ $0.count > length && $0[length] == group[0][length] }) { length += 1 }
                let rest = fresh(besides: names)
                let at = bodies[name]!.firstIndex { $0.first == shared }!
                bodies[name]!.removeAll { $0.first == shared }
                bodies[name]!.insert(Array(group[0].prefix(length)) + [rest], at: at)
                bodies[rest] = group.map { Array($0.dropFirst(length)) }
                names.insert(rest, at: i + 1)
            } else {
                i += 1
            }
        }
        return ContextFreeGrammar(rules: names.flatMap { name in bodies[name]!.map { ProductionRule(lhs: name, rhs: $0) } }, start: start)
    }

    private func fresh(besides names: [String]) -> String {
        ["R", "Q", "P", "U", "V", "W"].first { !names.contains($0) && !terminals.contains($0) } ?? "R\(names.count)"
    }
}
