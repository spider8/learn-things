import Foundation
import LearnCore

/// What can be known about an EBNF grammar without generating the parser.
public struct GrammarAnalysis: Sendable {
    public let rules: [GrammarRule]
    /// Rules that can start with themselves, directly or indirectly.
    public let leftRecursive: [String]
    /// The calls descent makes without reading anything, from the first rule until one repeats:
    /// `[expr, expr]`, or `[expr, term, term]`. Empty when it doesn't loop right at the start.
    public let descentLoop: [String]
    /// Nonterminals used and never defined.
    public let undefined: [String]
    /// Rules defined and never reached from the first one.
    public let unreachable: [String]
    public let nullable: Set<String>
    /// Names with more than one rule.
    public let duplicated: [String]
    /// Rules with a `{ x }` where `x` may read nothing: the descent loop spins without advancing.
    public let emptyLoops: [String]
    /// Rules that are certainly ambiguous: the rule can start and can end with itself, as in `expr
    /// = expr "+" expr | number`, and the same input gets two trees. It doesn't find every
    /// ambiguity, because no program can.
    public let ambiguous: [String]
    /// Rules with no case that terminates, such as `a = "(" a ")"`: no finite text satisfies them.
    public let endless: [String]
    /// Rules with an impossible range: backwards, or with a bound that isn't a character.
    public let badRanges: [String]
    /// Rules with an alternative that another in the same choice already covers entirely: repeated,
    /// or a character from a neighboring range.
    public let coveredAlternatives: [String]

    /// The left-recursive rules written with repetition: `e = e "+" t | t` becomes `e = t { "+" t
    /// }`. Only those that start with themselves and stop being recursive with the change.
    public let withRepetition: [GrammarRule]

    /// How many warnings the screen shows: one per kind of problem, with the rule names together. A
    /// grammar with no rules counts as one.
    public var problemCount: Int {
        if rules.isEmpty { return 1 }
        return [leftRecursive, undefined, unreachable, duplicated, emptyLoops, ambiguous, endless, badRanges, coveredAlternatives].count { !$0.isEmpty }
    }

    public init(rules: [GrammarRule]) {
        self.rules = rules
        var names: [String] = [], duplicated: [String] = []
        for name in rules.map(\.name) {
            if !names.contains(name) { names.append(name) } else if !duplicated.contains(name) { duplicated.append(name) }
        }
        self.duplicated = duplicated
        let defined = Set(names)

        // Nullables by fixed point: a rule is nullable if the right-hand side can read nothing.
        var nullable = Set<String>()
        var changed = true
        while changed {
            changed = false
            for rule in rules where !nullable.contains(rule.name) && Self.leftmost(rule.expr, nullable).nullable {
                nullable.insert(rule.name)
                changed = true
            }
        }
        self.nullable = nullable

        // A → B when B can appear at the left end of A. Left recursion is A reaching itself in this
        // graph.
        var edges: [String: Set<String>] = [:]
        for rule in rules { edges[rule.name, default: []].formUnion(Self.leftmost(rule.expr, nullable).names) }
        func reaches(_ from: String, _ target: String) -> Bool {
            var seen = Set<String>(), queue = Array(edges[from] ?? [])
            while let n = queue.popLast() {
                if n == target { return true }
                if seen.insert(n).inserted { queue.append(contentsOf: edges[n] ?? []) }
            }
            return false
        }
        let leftRecursive = names.filter { reaches($0, $0) }
        self.leftRecursive = leftRecursive

        /// The shortest path from `from` to one of `targets`, with at least one call.
        func calls(from: String, to targets: [String]) -> [String]? {
            var paths = [[from]], seen = Set<String>()
            while !paths.isEmpty {
                let path = paths.removeFirst()
                for next in names where edges[path[path.count - 1]]?.contains(next) == true && seen.insert(next).inserted {
                    if targets.contains(next) { return path + [next] }
                    paths.append(path + [next])
                }
            }
            return nil
        }
        if let start = names.first,
           let entry = leftRecursive.contains(start) ? [start] : calls(from: start, to: leftRecursive),
           let rule = entry.last, let cycle = calls(from: rule, to: [rule]) {
            descentLoop = entry + cycle.dropFirst()
        } else {
            descentLoop = []
        }

        var used: [String] = []
        for rule in rules { for r in rule.expr.references where !used.contains(r) { used.append(r) } }
        undefined = used.filter { !defined.contains($0) }

        var reached = Set<String>(), queue = names.first.map { [$0] } ?? []
        let byName = Dictionary(rules.map { ($0.name, $0) }, uniquingKeysWith: { a, _ in a })
        while let n = queue.popLast() {
            guard reached.insert(n).inserted, let rule = byName[n] else { continue }
            queue.append(contentsOf: rule.expr.references)
        }
        unreachable = names.filter { !reached.contains($0) }

        let looping = Set(rules.filter { Self.repeatsNothing($0.expr, nullable) }.map(\.name))
        emptyLoops = names.filter(looping.contains)

        // A rule that doesn't terminate in any text has no tree at all. Names with no rule count as
        // tokens.
        var productive = Set(used).subtracting(defined)
        changed = true
        while changed {
            changed = false
            for rule in rules where !productive.contains(rule.name) && Self.derivesText(rule.expr, productive) {
                productive.insert(rule.name)
                changed = true
            }
        }
        endless = names.filter { !productive.contains($0) }
        func named(where check: (GrammarExpr) -> Bool) -> [String] {
            let found = Set(rules.filter { Self.contains($0.expr, where: check) }.map(\.name))
            return names.filter(found.contains)
        }
        badRanges = named {
            guard case .range(let from, let to) = $0 else { return false }
            return from.count != 1 || to.count != 1 || !Self.inOrder(from, to)
        }
        coveredAlternatives = named {
            guard case .choice(let alts) = $0 else { return false }
            return alts.indices.contains { i in alts.indices.contains { $0 != i && Self.covers(alts[$0], alts[i]) } }
        }

        ambiguous = names.filter { name in
            let own = rules.filter { $0.name == name }.map(\.expr)
            return productive.contains(name) && own.contains { Self.edge($0, is: name, last: false) } && own.contains { Self.edge($0, is: name, last: true) }
        }

        let hopeless = duplicated + ambiguous
        withRepetition = rules.filter { leftRecursive.contains($0.name) && !hopeless.contains($0.name) }
            .compactMap { rule -> GrammarRule? in
                let alts = if case .choice(let alts) = rule.expr { alts } else { [rule.expr] }
                var bases: [GrammarExpr] = [], tails: [GrammarExpr] = []
                for alt in alts {
                    if case .sequence(let items) = alt, items.first == .nonterminal(rule.name) {
                        let tail = items.count == 2 ? items[1] : .sequence(Array(items.dropFirst()))
                        // A tail that can be empty would become a loop that spins without advancing.
                        if Self.leftmost(tail, nullable).nullable { return nil }
                        tails.append(tail)
                    } else if Self.leftmost(alt, nullable).names.contains(where: { $0 == rule.name || reaches($0, rule.name) }) {
                        return nil
                    } else {
                        bases.append(alt)
                    }
                }
                guard let base = bases.first, let tail = tails.first else { return nil }
                return GrammarRule(name: rule.name, expr: .sequence([
                    bases.count == 1 ? base : .choice(bases),
                    .repetition(tails.count == 1 ? tail : .choice(tails)),
                ]))
            }
    }

    public init(source: String, language: AppLanguage) throws {
        self.init(rules: try EBNF.parse(source, language: language))
    }

    private static func repeatsNothing(_ expr: GrammarExpr, _ nullable: Set<String>) -> Bool {
        switch expr {
        case .terminal, .range, .special, .nonterminal: false
        case .repetition(let e): leftmost(e, nullable).nullable || repeatsNothing(e, nullable)
        case .optional(let e): repeatsNothing(e, nullable)
        case .sequence(let items), .choice(let items): items.contains { repeatsNothing($0, nullable) }
        }
    }

    /// The expression, or one inside it, passes `check`.
    private static func contains(_ expr: GrammarExpr, where check: (GrammarExpr) -> Bool) -> Bool {
        if check(expr) { return true }
        return switch expr {
        case .terminal, .range, .special, .nonterminal: false
        case .optional(let e), .repetition(let e): contains(e, where: check)
        case .sequence(let items), .choice(let items): items.contains { contains($0, where: check) }
        }
    }

    /// In code point order, which is the range's. `String`'s order normalizes accents.
    private static func inOrder(_ a: String, _ b: String) -> Bool {
        !b.unicodeScalars.lexicographicallyPrecedes(a.unicodeScalars)
    }

    /// Everything `other` reads, `expr` reads too. It only says yes when that can be seen without
    /// expanding the rules.
    private static func covers(_ expr: GrammarExpr, _ other: GrammarExpr) -> Bool {
        if expr == other { return true }
        guard case .range(let from, let to) = expr, from.count == 1, to.count == 1 else { return false }
        return switch other {
        case .terminal(let s): s.count == 1 && inOrder(from, s) && inOrder(s, to)
        case .range(let a, let b): a.count == 1 && b.count == 1 && inOrder(from, a) && inOrder(a, b) && inOrder(b, to)
        default: false
        }
    }

    private static func derivesText(_ expr: GrammarExpr, _ productive: Set<String>) -> Bool {
        switch expr {
        case .terminal, .range, .special, .optional, .repetition: true
        case .nonterminal(let n): productive.contains(n)
        case .choice(let alts): alts.contains { derivesText($0, productive) }
        case .sequence(let items): items.allSatisfy { derivesText($0, productive) }
        }
    }

    /// The first (or last) symbol of some alternative is the rule `name`.
    private static func edge(_ expr: GrammarExpr, is name: String, last: Bool) -> Bool {
        switch expr {
        case .terminal, .range, .special: false
        case .nonterminal(let n): n == name
        case .optional(let e), .repetition(let e): edge(e, is: name, last: last)
        case .choice(let alts): alts.contains { edge($0, is: name, last: last) }
        case .sequence(let items): (last ? items.last : items.first).map { edge($0, is: name, last: last) } ?? false
        }
    }

    static func leftmost(_ expr: GrammarExpr, _ nullable: Set<String>) -> (names: Set<String>, nullable: Bool) {
        switch expr {
        case .terminal(let s): return ([], s.isEmpty)
        case .range, .special: return ([], false)
        case .nonterminal(let n): return ([n], nullable.contains(n))
        case .optional(let e), .repetition(let e): return (leftmost(e, nullable).names, true)
        case .choice(let alts):
            var names = Set<String>(), anyNullable = false
            for a in alts {
                let r = leftmost(a, nullable)
                names.formUnion(r.names)
                anyNullable = anyNullable || r.nullable
            }
            return (names, anyNullable)
        case .sequence(let items):
            var names = Set<String>()
            for item in items {
                let r = leftmost(item, nullable)
                names.formUnion(r.names)
                if !r.nullable { return (names, false) }
            }
            return (names, true)
        }
    }
}

/// The calculator grammar the bench analyzes, the way one writes it first: with left recursion.
public enum CalcGrammar {
    public static let fileName = "calc.gram"

    public static func source(for language: AppLanguage) -> String {
        switch language {
        case .en:
            """
            (* calc.gram: the workbench grammar *)
            expr   = expr ( "+" | "-" ) term | term ;
            term   = term ( "*" | "/" ) unary | unary ;
            unary  = "-" unary | power ;
            power  = factor "^" unary | factor ;
            factor = number | "(" expr ")" ;
            number = "0".."9" { "0".."9" } ;
            """
        case .pt:
            """
            (* calc.gram: a gramática da bancada *)
            expr   = expr ( "+" | "-" ) term | term ;
            term   = term ( "*" | "/" ) unary | unary ;
            unary  = "-" unary | power ;
            power  = factor "^" unary | factor ;
            factor = number | "(" expr ")" ;
            number = "0".."9" { "0".."9" } ;
            """
        }
    }

}
