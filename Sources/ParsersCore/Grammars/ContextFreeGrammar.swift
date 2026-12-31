import Foundation
import LearnCore

/// A context-free grammar in simple productions, the raw material of the table algorithms: FIRST
/// and FOLLOW, LL(1), the LR automata and derivations. The EBNF the learner writes is another type
/// (`EBNF`); here there is no repetition or optional.
public struct ContextFreeGrammar: Sendable, Hashable {
    public let rules: [ProductionRule]
    public let start: String
    /// In the order the rules define them.
    public let nonterminals: [String]
    /// In order of appearance.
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

    /// One rule per line, `E : E + T | T`, with symbols separated by spaces and the empty
    /// alternative left blank. Only for the grammars written in the course's code.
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

    /// The same grammar with `S' → S` in front, so the automaton has a single point of arrival.
    public var augmented: ContextFreeGrammar {
        ContextFreeGrammar(rules: [ProductionRule(lhs: "S'", rhs: [start])] + rules)
    }
}

extension ProductionRule {
    public init(lhs: String, rhs: [String]) {
        self.init(lhs: lhs, rhs: rhs, text: "\(lhs) → \(rhs.isEmpty ? "ε" : rhs.joined(separator: " "))")
    }
}

// MARK: The chapters' grammars

extension ContextFreeGrammar {
    /// The usual one: layered precedence and left recursion.
    public static let expression = ContextFreeGrammar("""
    E : E + T | T
    T : T * F | F
    F : ( E ) | num
    """)
    /// The same language without left recursion, as LL(1) requires.
    public static let rightRecursiveExpression = expression.removingLeftRecursion()
    /// Short and ambiguous: precedence comes from outside.
    public static let ambiguousExpression = ContextFreeGrammar("E : E + E | E * E | num")
    public static let list = ContextFreeGrammar("""
    L : [ I ]
    I : n M |
    M : , n M |
    """)
    /// The dangling else already factored: `R` is what remains after the inner statement.
    public static let danglingElse = ContextFreeGrammar("""
    S : if b S R | x
    R : else S |
    """)
    public static let commonPrefix = ContextFreeGrammar("C : id = n | id ( ) | id")
    /// Assignment with pointers: LALR(1), but not SLR(1).
    public static let pointerAssignment = ContextFreeGrammar("""
    S : L = R | R
    L : * R | id
    R : L
    """)
    /// LR(1), but not LALR(1).
    public static let mergeSensitive = ContextFreeGrammar("""
    S : a A d | b B d | a B e | b A e
    A : c
    B : c
    """)
    /// A run of `a` that is only explained by the last letter: LR(1), and LL(k) for no k.
    public static let decidedAtTheEnd = ContextFreeGrammar("""
    S : A c | B d
    A : a A | a
    B : a B | a
    """)
}

// MARK: Transformations for LL(1)

extension ContextFreeGrammar {
    /// The equivalent grammar without left recursion. The nonterminals come in order; in each one,
    /// rules that start with an earlier one are replaced by its rules, and the remaining direct
    /// recursion `A → A α | β` becomes `A → β A'` and `A' → α A' | ε`. Assumes there is no cycle or
    /// empty rule in the input.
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

    /// Alternatives that start alike become one, and the choice moves to a new nonterminal.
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
