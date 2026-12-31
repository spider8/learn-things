import LearnCore

/// A derivation in progress: the sentential form is the tree's frontier, and each replacement hangs
/// a production's right-hand side under the replaced nonterminal.
public struct Derivation: Sendable {
    public enum Order: String, CaseIterable, Sendable { case leftmost, rightmost, free }

    public struct Symbol: Sendable, Hashable, Identifiable {
        public let id: Int
        public let name: String
        /// The terminal's text after being aligned with the input: `1` instead of `num`.
        public let text: String
        public let isNonterminal: Bool
    }

    public struct Move: Sendable, Hashable {
        /// The replaced node.
        public let node: Int
        public let rule: Int
    }

    public let grammar: ContextFreeGrammar
    public let target: [(symbol: String, text: String)]
    public private(set) var moves: [Move] = []
    private var symbols: [Int: String] = [0: ""]
    private var children: [Int: [Int]] = [:]
    private var used: [Int: Int] = [:]
    /// The frontier nodes, in text order.
    public private(set) var frontier = [0]

    public init(_ grammar: ContextFreeGrammar, target: [(symbol: String, text: String)]) {
        self.grammar = grammar
        self.target = target
        symbols[0] = grammar.start
    }

    public var isComplete: Bool { frontier.allSatisfy { !grammar.isNonterminal(symbols[$0]!) } }
    public var matchesTarget: Bool { isComplete && frontier.map { symbols[$0]! } == target.map(\.symbol) }

    public mutating func apply(_ rule: Int, to node: Int) {
        guard let at = frontier.firstIndex(of: node), symbols[node] == grammar.rules[rule].lhs else { return }
        let ids = grammar.rules[rule].rhs.indices.map { symbols.count + $0 }
        for (id, symbol) in zip(ids, grammar.rules[rule].rhs) { symbols[id] = symbol }
        children[node] = ids
        used[node] = rule
        frontier.replaceSubrange(at...at, with: ids)
        moves.append(Move(node: node, rule: rule))
    }

    /// The derivation with only the first `count` replacements.
    public func rewound(to count: Int) -> Derivation {
        moves.prefix(count).reduce(into: Derivation(grammar, target: target)) { $0.apply($1.rule, to: $1.node) }
    }

    /// Can the text still be reached by replacing what is left?
    public var reachesTarget: Bool { alignment != nil }

    /// The replacement the order asks for now: the nonterminal at the end and the production that
    /// still leads to the text.
    public func forcedMove(_ order: Order) -> Move? {
        let open = frontier.filter { grammar.isNonterminal(symbols[$0]!) }
        guard let node = order == .rightmost ? open.last : open.first else { return nil }
        return grammar.alternatives(of: symbols[node]!).lazy.map { Move(node: node, rule: $0) }.first { move in
            var next = self
            next.apply(move.rule, to: move.node)
            return next.reachesTarget
        }
    }

    /// The whole derivation in one order, one replacement at a time.
    public func completed(_ order: Order) -> Derivation {
        var next = self
        while let move = next.forcedMove(order) { next.apply(move.rule, to: move.node) }
        return next
    }

    public var form: [Symbol] {
        let starts = alignment
        return frontier.enumerated().map { i, id in
            let name = symbols[id]!, nonterminal = grammar.isNonterminal(name)
            return Symbol(id: id, name: name, text: nonterminal ? name : starts.map { target[$0[i]].text } ?? name, isNonterminal: nonterminal)
        }
    }

    public func productions(for node: Int) -> [Int] { grammar.alternatives(of: symbols[node]!) }

    public var tree: GuideTree {
        let texts = Dictionary(uniqueKeysWithValues: form.map { ($0.id, $0.text) })
        func build(_ id: Int) -> GuideTree {
            let name = symbols[id]!, open = children[id] == nil && grammar.isNonterminal(name)
            return GuideTree(
                id: id, label: texts[id] ?? name, kind: grammar.isNonterminal(name) ? "nt" : SymbolKind.of(name),
                cls: open ? "is-ghost" : nil, children: (children[id] ?? []).map(build)
            )
        }
        return build(0)
    }

    /// Where each frontier symbol starts in the text, if it can still reach it.
    private var alignment: [Int]? {
        let names = frontier.map { symbols[$0]! }
        var known: [Key: Bool] = [:]
        func derives(_ symbol: String, _ from: Int, _ to: Int) -> Bool {
            guard grammar.isNonterminal(symbol) else { return to == from + 1 && target[from].symbol == symbol }
            let key = Key(symbol: symbol, from: from, to: to)
            if let answer = known[key] { return answer }
            known[key] = false
            let answer = grammar.alternatives(of: symbol).contains { split(grammar.rules[$0].rhs[...], from, to) != nil }
            known[key] = answer
            return answer
        }
        // No rule is empty: each symbol takes at least one token, and left recursion shrinks.
        func split(_ sequence: ArraySlice<String>, _ from: Int, _ to: Int) -> [Int]? {
            guard let first = sequence.first else { return from == to ? [] : nil }
            guard to - from >= sequence.count else { return nil }
            if sequence.count == 1 { return derives(first, from, to) ? [from] : nil }
            for middle in (from + 1)...(to - sequence.count + 1) where derives(first, from, middle) {
                if let rest = split(sequence.dropFirst(), middle, to) { return [from] + rest }
            }
            return nil
        }
        return split(names[...], 0, target.count)
    }

    private struct Key: Hashable { let symbol: String; let from: Int; let to: Int }
}

/// An arithmetic text as pairs (grammar symbol, text).
public func arithmeticTokens(_ source: String) -> [(symbol: String, text: String)] {
    source.split(separator: " ").map { (Int($0) == nil ? String($0) : "num", String($0)) }
}

/// All the trees `E → E op E | num` gives a run of operands.
public enum Readings {
    /// In the order of the operator that ends up at the root, from left to right.
    public static func all(_ operands: [Int], _ op: String) -> [GuideTree] {
        var ids = 0
        func node(_ label: String, _ kind: String, _ children: [GuideTree] = []) -> GuideTree {
            ids += 1
            return GuideTree(id: ids, label: label, kind: kind, children: children)
        }
        func relabel(_ tree: GuideTree) -> GuideTree { node(tree.label, tree.kind, tree.children.map(relabel)) }
        func trees(_ range: Range<Int>) -> [GuideTree] {
            if range.count == 1 { return [node("\(operands[range.lowerBound])", "num")] }
            return range.dropFirst().flatMap { split in
                let left = trees(range.lowerBound..<split), right = trees(split..<range.upperBound)
                return left.flatMap { a in right.map { b in node(op, "op", [relabel(a), relabel(b)]) } }
            }
        }
        return trees(operands.indices)
    }

    /// The only one of the layered grammar: everything grouped to the left.
    public static func layered(_ operands: [Int], _ op: String) -> GuideTree {
        var ids = 0
        func node(_ label: String, _ kind: String, _ children: [GuideTree] = []) -> GuideTree {
            ids += 1
            return GuideTree(id: ids, label: label, kind: kind, children: children)
        }
        return operands.dropFirst().reduce(node("\(operands[0])", "num")) { node(op, "op", [$0, node("\($1)", "num")]) }
    }
}

/// `if (a) if (b) x; else y;` with the `else` on each of the two `if`.
public enum DanglingElse {
    public enum Owner: String, CaseIterable, Sendable { case inner, outer }

    /// The statement that runs for each value of `a` and `b`; `nil` when none runs.
    public static func runs(_ owner: Owner, a: Bool, b: Bool) -> String? {
        switch owner {
        case .inner: a ? (b ? "x" : "y") : nil
        case .outer: a ? (b ? "x" : nil) : "y"
        }
    }

    public static let cases = [(true, true), (true, false), (false, true), (false, false)]

    public static func tree(_ owner: Owner) -> GuideTree {
        let x = TreeSketch("x", kind: "id"), y = TreeSketch("y", kind: "id"), a = TreeSketch("a", kind: "id"), b = TreeSketch("b", kind: "id")
        return switch owner {
        case .inner: TreeSketch("if", kind: "kw", [a, TreeSketch("if", kind: "kw", [b, x, y])]).numbered
        case .outer: TreeSketch("if", kind: "kw", [a, TreeSketch("if", kind: "kw", [b, x]), y]).numbered
        }
    }
}
