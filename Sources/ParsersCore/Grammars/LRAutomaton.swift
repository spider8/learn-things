import LearnCore

/// A grammar's LR automaton: the states are sets of items, and each edge moves the dot one place
/// forward over a symbol. It comes out with the same numbering as the guide's engine (`buildSLR`),
/// which the tests compare.
public struct LRAutomaton: Sendable {
    public struct Item: Hashable, Sendable {
        public let rule: Int
        public let dot: Int
    }

    public struct State: Hashable, Sendable {
        /// The items that arrived through the edge; the rest is closure.
        public let kernel: [Item]
        public let items: [Item]
        /// Only in automata with lookahead: the tokens that can come after each item, here.
        public let lookaheads: [Item: Set<String>]
    }

    public struct Edge: Hashable, Sendable {
        public let from: Int
        public let symbol: String
        public let to: Int
        /// The edge that created the destination state; the others go back to one that already existed.
        public let creates: Bool
    }

    /// With rule 0 `S' → S`.
    public let grammar: ContextFreeGrammar
    public let states: [State]
    /// In the order the construction finds them.
    public let edges: [Edge]
    private let targets: [[String: Int]]

    /// LR(0), the basis of SLR and LALR; with `lookahead`, canonical LR(1).
    public init(_ grammar: ContextFreeGrammar, lookahead: Bool = false) {
        let builder = Builder(grammar.augmented, lookahead: lookahead)
        self.init(grammar: builder.grammar, built: builder.run())
    }

    private init(grammar: ContextFreeGrammar, built: (states: [State], edges: [Edge])) {
        self.grammar = grammar
        states = built.states
        edges = built.edges
        var targets = Array(repeating: [String: Int](), count: built.states.count)
        for edge in built.edges { targets[edge.from][edge.symbol] = edge.to }
        self.targets = targets
    }

    public func target(of state: Int, on symbol: String) -> Int? { targets[state][symbol] }

    public func isComplete(_ item: Item) -> Bool { item.dot == grammar.rules[item.rule].rhs.count }

    /// The symbol the item expects, right after the dot.
    public func expected(by item: Item) -> String? {
        let rhs = grammar.rules[item.rule].rhs
        return item.dot < rhs.count ? rhs[item.dot] : nil
    }

    public func text(of item: Item) -> String {
        let rule = grammar.rules[item.rule]
        var rhs = rule.rhs
        rhs.insert("•", at: item.dot)
        return "\(rule.lhs) → \(rhs.joined(separator: " "))"
    }

    /// A state's items one closure pass at a time: the kernel, what it pulls in, what that pulls in.
    public func closureRounds(of state: Int) -> [[Item]] {
        let all = states[state].items
        var rounds = [states[state].kernel]
        while true {
            let known = rounds.flatMap { $0 }
            let wanted = Set(rounds.last!.compactMap(expected))
            let next = all.filter { !known.contains($0) && $0.dot == 0 && wanted.contains(grammar.rules[$0.rule].lhs) }
            if next.isEmpty { return rounds }
            rounds.append(next)
        }
    }

    /// Walks the automaton with a stack of symbols. Stops at the first one that continues no viable prefix.
    public func walk(_ symbols: [String]) -> (states: [Int], stuckAt: Int?) {
        var path = [0]
        for (i, symbol) in symbols.enumerated() {
            guard let next = target(of: path.last!, on: symbol) else { return (path, i) }
            path.append(next)
        }
        return (path, nil)
    }

    /// LR(1) states with the same core become one, with the lookaheads added up: that is LALR(1).
    public func merged() -> (automaton: LRAutomaton, groups: [[Int]]) {
        var groups: [[Int]] = [], groupOf: [Int] = []
        for (s, state) in states.enumerated() {
            if let g = groups.firstIndex(where: { Set(states[$0[0]].items) == Set(state.items) }) {
                groups[g].append(s)
                groupOf.append(g)
            } else {
                groupOf.append(groups.count)
                groups.append([s])
            }
        }
        let fused = groups.map { group in
            State(kernel: states[group[0]].kernel, items: states[group[0]].items,
                  lookaheads: group.reduce(into: [:]) { sum, s in sum.merge(states[s].lookaheads) { $0.union($1) } })
        }
        var seen: Set<Edge> = [], edges: [Edge] = [], reached: Set<Int> = [0]
        for edge in self.edges {
            let to = groupOf[edge.to]
            let candidate = Edge(from: groupOf[edge.from], symbol: edge.symbol, to: to, creates: !reached.contains(to))
            guard !seen.contains(where: { $0.from == candidate.from && $0.symbol == candidate.symbol }) else { continue }
            seen.insert(candidate)
            edges.append(candidate)
            reached.insert(to)
        }
        return (LRAutomaton(grammar: grammar, built: (fused, edges)), groups)
    }

    private struct Builder {
        let grammar: ContextFreeGrammar
        let lookahead: Bool
        let sets: FirstFollow

        init(_ grammar: ContextFreeGrammar, lookahead: Bool) {
            self.grammar = grammar
            self.lookahead = lookahead
            sets = FirstFollow(grammar)
        }

        func run() -> (states: [State], edges: [Edge]) {
            let root = Item(rule: 0, dot: 0)
            var states = [close([root], lookahead ? [root: ["$"]] : [:])]
            var edges: [Edge] = []
            var next = 0
            while next < states.count {
                let state = states[next]
                for symbol in expectedSymbols(state) {
                    let moved = state.items.filter { expected($0) == symbol }
                    let kernel = moved.map { Item(rule: $0.rule, dot: $0.dot + 1) }
                    let carried = Dictionary(uniqueKeysWithValues: zip(kernel, moved.map { state.lookaheads[$0] ?? [] }))
                    let target = close(kernel, lookahead ? carried : [:])
                    let known = states.firstIndex { Set($0.items) == Set(target.items) && $0.lookaheads == target.lookaheads }
                    edges.append(Edge(from: next, symbol: symbol, to: known ?? states.count, creates: known == nil))
                    if known == nil { states.append(target) }
                }
                next += 1
            }
            return (states, edges)
        }

        private func expected(_ item: Item) -> String? {
            let rhs = grammar.rules[item.rule].rhs
            return item.dot < rhs.count ? rhs[item.dot] : nil
        }

        private func expectedSymbols(_ state: State) -> [String] {
            state.items.compactMap(expected).reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
        }

        /// The closure: whoever expects a nonterminal also expects the start of each of its
        /// productions. With lookahead, what can come after is the FIRST of what remains in the
        /// rule, plus the item's own when the rest vanishes.
        private func close(_ kernel: [Item], _ start: [Item: Set<String>]) -> State {
            var items = kernel, ahead = start
            var changed = true
            while changed {
                changed = false
                var i = 0
                while i < items.count {
                    let item = items[i]
                    i += 1
                    guard let symbol = expected(item), grammar.isNonterminal(symbol) else { continue }
                    let rest = sets.first(of: grammar.rules[item.rule].rhs.dropFirst(item.dot + 1))
                    let after = rest.vanishes ? rest.terminals.union(ahead[item] ?? []) : rest.terminals
                    for rule in grammar.alternatives(of: symbol) {
                        let opened = Item(rule: rule, dot: 0)
                        if !items.contains(opened) { items.append(opened); changed = true }
                        if lookahead, !after.isSubset(of: ahead[opened] ?? []) { ahead[opened, default: []].formUnion(after); changed = true }
                    }
                }
            }
            return State(kernel: kernel, items: items, lookaheads: ahead)
        }
    }
}

/// Which columns each family puts the reduces in. The parser loop is the same for all.
public enum LRMethod: String, CaseIterable, Sendable {
    case lr0, slr, lalr, lr1

    public var name: String {
        switch self {
        case .lr0: "LR(0)"
        case .slr: "SLR(1)"
        case .lalr: "LALR(1)"
        case .lr1: "LR(1)"
        }
    }
}

public struct LRTable: Sendable {
    public enum Action: Hashable, Sendable {
        case shift(Int), reduce(Int), accept

        /// As the table writes it: s5, r4, acc.
        public var label: String {
            switch self {
            case .shift(let state): "s\(state)"
            case .reduce(let rule): "r\(rule)"
            case .accept: "acc"
            }
        }

        public var isShift: Bool { if case .shift = self { true } else { false } }
    }

    public struct Conflict: Hashable, Sendable {
        public let state: Int
        public let token: String
        public let actions: [Action]
        public var isShiftReduce: Bool { actions.contains(where: \.isShift) }
    }

    public let method: LRMethod
    public let automaton: LRAutomaton
    public let terminals: [String]
    /// One row per state; more than one action in a cell is a conflict.
    public let actions: [[String: [Action]]]
    public let conflicts: [Conflict]

    public init(_ grammar: ContextFreeGrammar, method: LRMethod) {
        let automaton = switch method {
        case .lr0, .slr: LRAutomaton(grammar)
        case .lr1: LRAutomaton(grammar, lookahead: true)
        case .lalr: LRAutomaton(grammar, lookahead: true).merged().automaton
        }
        self.method = method
        self.automaton = automaton
        let sets = FirstFollow(automaton.grammar)
        let terminals = grammar.terminals + ["$"]
        self.terminals = terminals
        let actions = automaton.states.indices.map { s in
            var row: [String: [Action]] = [:]
            for terminal in terminals {
                if let to = automaton.target(of: s, on: terminal) { row[terminal] = [.shift(to)] }
            }
            for item in automaton.states[s].items where automaton.isComplete(item) {
                if item.rule == 0 { row["$", default: []].append(.accept); continue }
                for terminal in Self.columns(of: item, in: s, method, automaton, sets, terminals) {
                    row[terminal, default: []].append(.reduce(item.rule))
                }
            }
            return row
        }
        self.actions = actions
        conflicts = actions.indices.flatMap { s in
            terminals.compactMap { token in
                actions[s][token].flatMap { $0.count > 1 ? Conflict(state: s, token: token, actions: $0) : nil }
            }
        }
    }

    /// The tokens on which a complete item reduces.
    public func columns(of item: LRAutomaton.Item, in state: Int) -> [String] {
        terminals.filter { actions[state][$0]?.contains(.reduce(item.rule)) == true }
    }

    private static func columns(
        of item: LRAutomaton.Item, in state: Int, _ method: LRMethod, _ automaton: LRAutomaton, _ sets: FirstFollow, _ terminals: [String]
    ) -> [String] {
        switch method {
        case .lr0: terminals
        case .slr: terminals.filter(sets.follow[automaton.grammar.rules[item.rule].lhs]!.contains)
        case .lalr, .lr1: terminals.filter((automaton.states[state].lookaheads[item] ?? []).contains)
        }
    }
}

/// yacc's `%left`, `%right` and `%nonassoc` declarations, from lowest to highest precedence.
public struct Precedence: Sendable, Hashable {
    public enum Associativity: String, CaseIterable, Sendable { case left, right, nonassoc }

    public struct Level: Sendable, Hashable, Identifiable {
        public var associativity: Associativity
        public var tokens: [String]
        public var id: String { tokens.joined() }

        public init(_ associativity: Associativity, _ tokens: [String]) {
            self.associativity = associativity
            self.tokens = tokens
        }

        public var text: String { "%\(associativity.rawValue) " + tokens.map { "'\($0)'" }.joined(separator: " ") }
    }

    public enum Verdict: Hashable, Sendable {
        case shift, reduce, error
        /// One of the two has no precedence: the conflict stays, and yacc shifts.
        case undecided
    }

    public var levels: [Level]

    public init(_ levels: [Level]) { self.levels = levels }

    /// 1 is the lowest.
    public func level(of token: String) -> Int? { levels.firstIndex { $0.tokens.contains(token) }.map { $0 + 1 } }

    /// A rule has the precedence of its last terminal.
    public func level(of rule: ProductionRule, in grammar: ContextFreeGrammar) -> Int? {
        Self.lastTerminal(of: rule, in: grammar).flatMap(level(of:))
    }

    public static func lastTerminal(of rule: ProductionRule, in grammar: ContextFreeGrammar) -> String? {
        rule.rhs.last { !grammar.isNonterminal($0) }
    }

    /// The comparison yacc makes on each shift/reduce conflict.
    public func decide(reduce rule: ProductionRule, orShift token: String, in grammar: ContextFreeGrammar) -> Verdict {
        guard let ruleLevel = level(of: rule, in: grammar), let tokenLevel = level(of: token) else { return .undecided }
        if tokenLevel != ruleLevel { return tokenLevel > ruleLevel ? .shift : .reduce }
        return switch levels[tokenLevel - 1].associativity {
        case .left: .reduce
        case .right: .shift
        case .nonassoc: .error
        }
    }
}

/// The LR loop running with a table that may have conflicts: at each one, it follows the given
/// choice or stops and asks.
public struct ConflictRun: Sendable {
    public enum Choice: Hashable, Sendable { case shift, reduce }

    public struct Entry: Sendable, Hashable {
        public let state: Int
        public let symbol: String?
        public let tree: GuideTree?
    }

    public struct Question: Hashable, Sendable {
        public let state: Int
        public let token: String
        public let rule: Int
        public let shiftTo: Int
    }

    public let stack: [Entry]
    public let position: Int
    /// The conflict where the loop stopped; `nil` when it reached the end or failed.
    public let question: Question?
    public let tree: GuideTree?
    /// The conflicts already answered, in order.
    public let answered: [Question]
    public let failed: Bool

    public init(_ table: LRTable, tokens: [(symbol: String, text: String)], choices: [Choice]) {
        let grammar = table.automaton.grammar
        var stack = [Entry(state: 0, symbol: nil, tree: nil)]
        var at = 0, ids = 0, answered: [Question] = [], pending = choices[...]
        var question: Question?, finished: GuideTree?, failed = false

        func node(_ label: String, _ kind: String, _ children: [GuideTree] = []) -> GuideTree {
            ids += 1
            return GuideTree(id: ids, label: label, kind: kind, children: children)
        }

        loop: while true {
            let state = stack.last!.state
            let token = at < tokens.count ? tokens[at].symbol : "$"
            guard let cell = table.actions[state][token] else { failed = true; break }
            var action = cell[0]
            if cell.count > 1, case .shift(let to)? = cell.first(where: \.isShift), case .reduce(let rule)? = cell.first(where: { !$0.isShift }) {
                let asked = Question(state: state, token: token, rule: rule, shiftTo: to)
                guard let choice = pending.popFirst() else { question = asked; break }
                answered.append(asked)
                action = choice == .shift ? .shift(to) : .reduce(rule)
            }
            switch action {
            case .shift(let to):
                stack.append(Entry(state: to, symbol: token, tree: node(tokens[at].text, SymbolKind.of(token))))
                at += 1
            case .reduce(let r):
                let rule = grammar.rules[r]
                let children = stack.suffix(rule.rhs.count).compactMap(\.tree)
                stack.removeLast(rule.rhs.count)
                let to = table.automaton.target(of: stack.last!.state, on: rule.lhs)!
                stack.append(Entry(state: to, symbol: rule.lhs, tree: Self.expression(children, node)))
            case .accept:
                finished = stack.last!.tree
                break loop
            }
        }
        self.stack = stack
        position = at
        self.question = question
        tree = finished
        self.answered = answered
        self.failed = failed
    }

    /// The abstract tree of `a op b`; a lone operand moves up as is.
    private static func expression(_ children: [GuideTree], _ node: (String, String, [GuideTree]) -> GuideTree) -> GuideTree {
        children.count == 3 ? node(children[1].label, "op", [children[0], children[2]]) : children[0]
    }
}

extension GuideTree {
    /// The value of an integer arithmetic tree.
    public var arithmeticValue: Int? {
        guard children.count == 2, let a = children[0].arithmeticValue, let b = children[1].arithmeticValue else { return Int(label) }
        return switch label {
        case "+": a + b
        case "-": a - b
        case "*": a * b
        case "^": (0..<max(b, 0)).reduce(1) { product, _ in product * a }
        default: nil
        }
    }

    /// The expression with the parentheses the tree implies.
    public func arithmeticText(outer: Bool = true) -> String {
        guard children.count == 2 else { return label }
        let text = "\(children[0].arithmeticText(outer: false)) \(label) \(children[1].arithmeticText(outer: false))"
        return outer ? text : "(\(text))"
    }
}
