import LearnCore

/// Uma derivação em andamento: a forma sentencial é a fronteira da árvore, e cada troca pendura o lado
/// direito de uma produção embaixo do não-terminal trocado.
public struct Derivation: Sendable {
    public enum Order: String, CaseIterable, Sendable { case leftmost, rightmost, free }

    public struct Symbol: Sendable, Hashable, Identifiable {
        public let id: Int
        public let name: String
        /// O texto do terminal depois de alinhado com a entrada: `1` em vez de `num`.
        public let text: String
        public let isNonterminal: Bool
    }

    public struct Move: Sendable, Hashable {
        /// O nó trocado.
        public let node: Int
        public let rule: Int
    }

    public let grammar: ContextFreeGrammar
    public let target: [(symbol: String, text: String)]
    public private(set) var moves: [Move] = []
    private var symbols: [Int: String] = [0: ""]
    private var children: [Int: [Int]] = [:]
    private var used: [Int: Int] = [:]
    /// Os nós da fronteira, na ordem do texto.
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

    /// A derivação com só as `count` primeiras trocas.
    public func rewound(to count: Int) -> Derivation {
        moves.prefix(count).reduce(into: Derivation(grammar, target: target)) { $0.apply($1.rule, to: $1.node) }
    }

    /// Ainda dá para chegar ao texto trocando o que falta?
    public var reachesTarget: Bool { alignment != nil }

    /// A troca que a ordem pede agora: o não-terminal da ponta e a produção que ainda leva ao texto.
    public func forcedMove(_ order: Order) -> Move? {
        let open = frontier.filter { grammar.isNonterminal(symbols[$0]!) }
        guard let node = order == .rightmost ? open.last : open.first else { return nil }
        return grammar.alternatives(of: symbols[node]!).lazy.map { Move(node: node, rule: $0) }.first { move in
            var next = self
            next.apply(move.rule, to: move.node)
            return next.reachesTarget
        }
    }

    /// A derivação inteira numa ordem, uma troca por vez.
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

    /// Onde cada símbolo da fronteira começa no texto, se ela ainda pode chegar a ele.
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
        // Nenhuma regra é vazia: cada símbolo ocupa pelo menos um token, e a recursão à esquerda encolhe.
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

/// Um texto de contas em pares (símbolo da gramática, texto).
public func arithmeticTokens(_ source: String) -> [(symbol: String, text: String)] {
    source.split(separator: " ").map { (Int($0) == nil ? String($0) : "num", String($0)) }
}

/// Todas as árvores que `E → E op E | num` dá a uma fila de operandos.
public enum Readings {
    /// Na ordem do operador que fica na raiz, da esquerda para a direita.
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

    /// A única da gramática em camadas: tudo agrupado à esquerda.
    public static func layered(_ operands: [Int], _ op: String) -> GuideTree {
        var ids = 0
        func node(_ label: String, _ kind: String, _ children: [GuideTree] = []) -> GuideTree {
            ids += 1
            return GuideTree(id: ids, label: label, kind: kind, children: children)
        }
        return operands.dropFirst().reduce(node("\(operands[0])", "num")) { node(op, "op", [$0, node("\($1)", "num")]) }
    }
}

/// `if (a) if (b) x; else y;` com o `else` em cada um dos dois `if`.
public enum DanglingElse {
    public enum Owner: String, CaseIterable, Sendable { case inner, outer }

    /// O comando que roda para cada valor de `a` e `b`; `nil` quando nenhum roda.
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
