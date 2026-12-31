import LearnCore

/// FIRST and FOLLOW computed by repetition until nothing changes, with the trace: each terminal
/// that enters a set remembers the rule that put it there and the fact it came from.
public struct FirstFollow: Sendable {
    public enum Fact: Hashable, Sendable {
        case nullable(String)
        case first(String, String)
        case follow(String, String)
    }

    public enum Reason: Hashable, Sendable {
        /// `$` in FOLLOW of the start symbol.
        case start
        /// The terminal is written in the rule, at position `at`.
        case terminal(rule: Int, at: Int)
        /// Came from the FIRST of the nonterminal at position `at`.
        case first(rule: Int, at: Int)
        /// Everything on the right-hand side can vanish.
        case vanishes(rule: Int)
        /// Came from the FOLLOW of the left-hand side, because nothing (or only what vanishes) comes after.
        case parent(rule: Int)

        public var rule: Int? {
            switch self {
            case .start: nil
            case .terminal(let rule, _), .first(let rule, _), .vanishes(let rule), .parent(let rule): rule
            }
        }
    }

    public struct Event: Hashable, Sendable {
        public let fact: Fact
        /// The pass in which it entered, counting from 1; the initial `$` enters in 0.
        public let pass: Int
        public let reason: Reason
        /// The earlier fact this one was copied from.
        public let source: Fact?
    }

    public let grammar: ContextFreeGrammar
    public private(set) var nullable: Set<String> = []
    public private(set) var first: [String: Set<String>] = [:]
    public private(set) var follow: [String: Set<String>] = [:]
    public private(set) var firstEvents: [Event] = []
    public private(set) var followEvents: [Event] = []
    /// How many passes ran, counting the last one, which changes nothing.
    public private(set) var firstPasses = 0
    public private(set) var followPasses = 0

    public init(_ grammar: ContextFreeGrammar) {
        self.grammar = grammar
        for name in grammar.nonterminals { first[name] = []; follow[name] = [] }
        runFirst()
        runFollow()
    }

    public var terminals: [String] { grammar.terminals + ["$"] }

    /// The rules that start with a nonterminal whose FIRST is still empty when the first pass reaches them.
    public var idleFirstRules: [Int] {
        let filled = firstEvents.filter { $0.pass == 1 }
        return grammar.rules.indices.filter { r in
            guard let name = grammar.rules[r].rhs.first, grammar.isNonterminal(name) else { return false }
            return !filled.contains { event in
                guard let from = event.reason.rule, from < r else { return false }
                return switch event.fact {
                case .first(name, _), .nullable(name): true
                default: false
                }
            }
        }
    }

    /// The FIRST of a sequence, and whether all of it can vanish.
    public func first(of sequence: some Collection<String>) -> (terminals: Set<String>, vanishes: Bool) {
        var found: Set<String> = []
        for symbol in sequence {
            guard grammar.isNonterminal(symbol) else { return (found.union([symbol]), false) }
            found.formUnion(first[symbol]!)
            if !nullable.contains(symbol) { return (found, false) }
        }
        return (found, true)
    }

    /// The path a fact arrived by, from the most recent to the origin.
    public func path(to fact: Fact) -> [Event] {
        let events = Dictionary(uniqueKeysWithValues: (firstEvents + followEvents).map { ($0.fact, $0) })
        var path: [Event] = [], current: Fact? = fact
        while let next = current, let event = events[next] {
            path.append(event)
            current = event.source
        }
        return path
    }

    private mutating func runFirst() {
        var changed = true
        while changed {
            changed = false
            firstPasses += 1
            for (r, rule) in grammar.rules.enumerated() {
                var vanishes = true
                for (at, symbol) in rule.rhs.enumerated() {
                    guard grammar.isNonterminal(symbol) else {
                        changed = add(symbol, toFirst: rule.lhs, .terminal(rule: r, at: at), from: nil) || changed
                        vanishes = false
                        break
                    }
                    for terminal in ordered(first[symbol]!) {
                        changed = add(terminal, toFirst: rule.lhs, .first(rule: r, at: at), from: .first(symbol, terminal)) || changed
                    }
                    if !nullable.contains(symbol) { vanishes = false; break }
                }
                if vanishes, nullable.insert(rule.lhs).inserted {
                    firstEvents.append(Event(fact: .nullable(rule.lhs), pass: firstPasses, reason: .vanishes(rule: r), source: rule.rhs.last.map { .nullable($0) }))
                    changed = true
                }
            }
        }
    }

    private mutating func add(_ terminal: String, toFirst name: String, _ reason: Reason, from source: Fact?) -> Bool {
        guard first[name]!.insert(terminal).inserted else { return false }
        firstEvents.append(Event(fact: .first(name, terminal), pass: firstPasses, reason: reason, source: source))
        return true
    }

    private mutating func runFollow() {
        follow[grammar.start]!.insert("$")
        followEvents.append(Event(fact: .follow(grammar.start, "$"), pass: 0, reason: .start, source: nil))
        var changed = true
        while changed {
            changed = false
            followPasses += 1
            for (r, rule) in grammar.rules.enumerated() {
                for (at, symbol) in rule.rhs.enumerated() where grammar.isNonterminal(symbol) {
                    var vanishes = true
                    for next in rule.rhs.indices.dropFirst(at + 1) {
                        let after = rule.rhs[next]
                        guard grammar.isNonterminal(after) else {
                            changed = add(after, toFollow: symbol, .terminal(rule: r, at: next), from: nil) || changed
                            vanishes = false
                            break
                        }
                        for terminal in ordered(first[after]!) {
                            changed = add(terminal, toFollow: symbol, .first(rule: r, at: next), from: .first(after, terminal)) || changed
                        }
                        if !nullable.contains(after) { vanishes = false; break }
                    }
                    guard vanishes, symbol != rule.lhs else { continue }
                    for terminal in ordered(follow[rule.lhs]!) {
                        changed = add(terminal, toFollow: symbol, .parent(rule: r), from: .follow(rule.lhs, terminal)) || changed
                    }
                }
            }
        }
    }

    private mutating func add(_ terminal: String, toFollow name: String, _ reason: Reason, from source: Fact?) -> Bool {
        guard follow[name]!.insert(terminal).inserted else { return false }
        followEvents.append(Event(fact: .follow(name, terminal), pass: followPasses, reason: reason, source: source))
        return true
    }

    /// A set in the order of the table's columns, so the trace is always the same.
    public func ordered(_ set: Set<String>) -> [String] { terminals.filter(set.contains) }
}

/// The LL(1) table of any grammar, with the cells that receive more than one production.
public struct LL1Analysis: Sendable {
    public struct Conflict: Hashable, Sendable {
        public enum Kind: Sendable {
            /// Two alternatives can start with the same token.
            case firstFirst
            /// An alternative starts with a token that can also come after the one that vanishes.
            case firstFollow
        }

        public let row: String
        public let column: String
        public let rules: [Int]
        public let kind: Kind
    }

    public let grammar: ContextFreeGrammar
    public let sets: FirstFollow
    /// Row, column, and the productions that fall there.
    public let cells: [String: [String: [Int]]]
    public let conflicts: [Conflict]

    public init(_ grammar: ContextFreeGrammar) {
        self.grammar = grammar
        let sets = FirstFollow(grammar)
        self.sets = sets
        var cells: [String: [String: [Int]]] = [:]
        for (r, rule) in grammar.rules.enumerated() {
            for column in Self.columns(of: rule, sets) { cells[rule.lhs, default: [:]][column, default: []].append(r) }
        }
        self.cells = cells
        conflicts = grammar.nonterminals.flatMap { row in
            sets.terminals.compactMap { column in
                guard let rules = cells[row]?[column], rules.count > 1 else { return nil }
                let begins = rules.filter { sets.first(of: grammar.rules[$0].rhs).terminals.contains(column) }
                return Conflict(row: row, column: column, rules: rules, kind: begins.count > 1 ? .firstFirst : .firstFollow)
            }
        }
    }

    private static func columns(of rule: ProductionRule, _ sets: FirstFollow) -> [String] {
        let (terminals, vanishes) = sets.first(of: rule.rhs)
        return sets.ordered(vanishes ? terminals.union(sets.follow[rule.lhs]!) : terminals)
    }

    /// The columns a production goes into.
    public func columns(of rule: Int) -> [String] { Self.columns(of: grammar.rules[rule], sets) }

    /// The tree of `tokens` by the table, with an ε leaf for each nonterminal that vanishes. `nil`
    /// if there is an error or conflict along the way.
    public func parse(_ tokens: [(symbol: String, text: String)]) -> GuideTree? {
        var at = 0, ids = 0
        func node(_ label: String, _ kind: String, _ children: [GuideTree] = []) -> GuideTree {
            ids += 1
            return GuideTree(id: ids, label: label, kind: kind, children: children)
        }
        func derive(_ symbol: String) -> GuideTree? {
            let next = at < tokens.count ? tokens[at].symbol : "$"
            guard grammar.isNonterminal(symbol) else {
                guard symbol == next else { return nil }
                at += 1
                return node(tokens[at - 1].text, SymbolKind.of(symbol))
            }
            guard let rules = cells[symbol]?[next], rules.count == 1 else { return nil }
            let rhs = grammar.rules[rules[0]].rhs
            if rhs.isEmpty { return node(symbol, "nt", [node("ε", "eof")]) }
            var children: [GuideTree] = []
            for part in rhs {
                guard let child = derive(part) else { return nil }
                children.append(child)
            }
            return node(symbol, "nt", children)
        }
        guard let tree = derive(grammar.start), at == tokens.count else { return nil }
        return tree
    }
}

/// A terminal's color category, like the guide's `termKind`.
public enum SymbolKind {
    public static func of(_ symbol: String) -> String {
        switch symbol {
        case "num", "n", "id", "x": symbol == "id" || symbol == "x" ? "id" : "num"
        case "+", "-", "*", "/", "^", "<", "=": "op"
        case "if", "else": "kw"
        case "$": "eof"
        default: "punct"
        }
    }
}
