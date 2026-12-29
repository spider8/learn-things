import LearnCore

/// A mesma entrada lida de cima para baixo e de baixo para cima, sincronizadas pelo token: o que cada lado já
/// decidiu depois de consumir `consumed` tokens e olhar o seguinte.
public struct ParserDirections: Sendable {
    public struct Side: Sendable {
        /// De cima para baixo, a árvore com o prometido em tracejado; de baixo para cima, os pedaços prontos.
        public let trees: [GuideTree]
        /// Em cima, as regras abertas, da raiz para baixo; embaixo, os símbolos na pilha.
        public let stack: [(symbol: String, kind: String)]
        /// Os nós decididos exatamente neste momento.
        public let fresh: Set<Int>
    }

    public let tokens: [(symbol: String, text: String)]
    /// O momento em que o lado de cima trava; `nil` se ele chega ao fim.
    public let blockedAt: Int?
    /// As produções entre as quais o lado de cima não consegue escolher.
    public let candidates: [ProductionRule]
    private let topTree: GuideTree
    private let bottomTree: GuideTree

    /// `aaac` e `aaad`: quem é a raiz só se sabe na última letra. `k` é quantos tokens o LL enxerga.
    public init(run count: Int, last: String, lookahead k: Int) {
        let grammar = ContextFreeGrammar.decidedAtTheEnd
        tokens = Array(repeating: ("a", "a"), count: count) + [(last, last)]
        let window = tokens.prefix(k).map(\.symbol)
        let open = grammar.alternatives(of: "S").filter { grammar.beginnings(of: grammar.rules[$0].rhs, upTo: k).contains(window) }
        candidates = open.map { grammar.rules[$0] }
        blockedAt = open.count > 1 ? 0 : nil
        let tree = LRTable(grammar, method: .lr1).tree(of: tokens)!
        topTree = tree
        bottomTree = tree
    }

    /// `1 + 2 * 3`: em cima, a gramática com repetição; embaixo, a recursiva à esquerda.
    public init(expression source: String, concrete: GuideTree) {
        tokens = arithmeticTokens(source)
        blockedAt = nil
        candidates = []
        topTree = concrete
        // Os mesmos nomes dos dois lados, para se ver que só a ordem muda.
        let names = ["E": "expr", "T": "term", "F": "factor"]
        func renamed(_ tree: GuideTree) -> GuideTree {
            GuideTree(id: tree.id, label: names[tree.label] ?? tree.label, kind: tree.kind, children: tree.children.map(renamed))
        }
        bottomTree = renamed(LRTable(.expression, method: .slr).tree(of: tokens)!)
    }

    /// De 0 (nada lido) até o fim da entrada.
    public var moments: Int { tokens.count + 1 }

    public func top(_ consumed: Int) -> Side {
        let at = blockedAt.map { min($0, consumed) } ?? consumed
        var fresh: Set<Int> = [], stack: [(String, String)] = []
        func build(_ tree: GuideTree, _ from: Int) -> GuideTree? {
            let width = tree.leafCount
            guard from <= at, blockedAt == nil || from == 0 && tree.id == topTree.id else { return nil }
            if tree.children.isEmpty { return from < at ? GuideTree(id: tree.id, label: tree.label, kind: tree.kind) : nil }
            let done = from + width <= at
            if from == at { fresh.insert(tree.id) }
            if !done { stack.append((tree.label, tree.kind)) }
            var offset = from, children: [GuideTree] = []
            for child in tree.children {
                if let shown = build(child, offset) { children.append(shown) }
                offset += child.leafCount
            }
            return GuideTree(id: tree.id, label: tree.label, kind: tree.kind, cls: done ? nil : "is-ghost", children: children)
        }
        let root = build(topTree, 0)
        return Side(trees: root.map { [$0] } ?? [], stack: stack.map { (symbol: $0.0, kind: $0.1) }, fresh: fresh)
    }

    public func bottom(_ consumed: Int) -> Side {
        var fresh: Set<Int> = [], roots: [GuideTree] = []
        func collect(_ tree: GuideTree, _ from: Int) {
            let end = from + tree.leafCount
            if end <= consumed { roots.append(tree); mark(tree, from); return }
            var offset = from
            for child in tree.children { collect(child, offset); offset += child.leafCount }
        }
        func mark(_ tree: GuideTree, _ from: Int) {
            if from + tree.leafCount == consumed { fresh.insert(tree.id) }
            var offset = from
            for child in tree.children { mark(child, offset); offset += child.leafCount }
        }
        collect(bottomTree, 0)
        return Side(trees: roots, stack: roots.map { (symbol: $0.label, kind: $0.kind) }, fresh: fresh)
    }

    /// As duas árvores prontas, para reservar o espaço.
    public var finished: [[GuideTree]] { [[topTree], [bottomTree]] }
}

extension GuideTree {
    public var leafCount: Int { children.isEmpty ? 1 : children.reduce(0) { $0 + $1.leafCount } }
}

extension ContextFreeGrammar {
    /// FIRST com `k` tokens: os começos, de até `k` terminais, do que a sequência pode gerar. Para em `k` porque
    /// cada volta só acrescenta começos novos, e eles são finitos.
    public func beginnings(of sequence: [String], upTo k: Int) -> Set<[String]> {
        var known: [String: Set<[String]>] = [:]
        func combine(_ parts: [String]) -> Set<[String]> {
            parts.reduce(into: [[]]) { done, symbol in
                let next: Set<[String]> = isNonterminal(symbol) ? known[symbol] ?? [] : [[symbol]]
                done = Set(done.flatMap { head in head.count >= k ? [head] : next.map { Array((head + $0).prefix(k)) } })
            }
        }
        var changed = true
        while changed {
            changed = false
            for rule in rules {
                let more = combine(rule.rhs)
                if !more.isSubset(of: known[rule.lhs] ?? []) { known[rule.lhs, default: []].formUnion(more); changed = true }
            }
        }
        return combine(sequence)
    }
}

extension LRTable {
    /// A árvore de derivação de uma entrada, por uma tabela sem conflitos; `nil` se há erro.
    public func tree(of tokens: [(symbol: String, text: String)]) -> GuideTree? {
        var states = [0], trees: [GuideTree] = [], at = 0, ids = 0
        func node(_ label: String, _ kind: String, _ children: [GuideTree] = []) -> GuideTree {
            ids += 1
            return GuideTree(id: ids, label: label, kind: kind, children: children)
        }
        while true {
            let token = at < tokens.count ? tokens[at].symbol : "$"
            guard let action = actions[states.last!][token]?.first else { return nil }
            switch action {
            case .shift(let to):
                states.append(to)
                trees.append(node(tokens[at].text, SymbolKind.of(token)))
                at += 1
            case .reduce(let r):
                let rule = automaton.grammar.rules[r]
                let children = Array(trees.suffix(rule.rhs.count))
                states.removeLast(rule.rhs.count)
                trees.removeLast(rule.rhs.count)
                states.append(automaton.target(of: states.last!, on: rule.lhs)!)
                trees.append(node(rule.lhs, "nt", children))
            case .accept:
                return trees.last
            }
        }
    }
}

/// A soma escrita de três jeitos em descida recursiva, com a pilha de chamadas a cada passo.
public enum LeftRecursion {
    public enum Form: String, CaseIterable, Sendable { case literal, loop, flipped }

    public struct Frame: Sendable, Hashable, Identifiable {
        public let id: Int
        /// O token em que o cursor estava na entrada da chamada.
        public let at: Int
        /// O que a chamada já montou.
        public var left: String?
    }

    public struct Step: Sendable, Hashable {
        public enum Kind: Sendable { case call, read, combine, giveBack, overflow, done }
        public let kind: Kind
        public let frames: [Frame]
        public let position: Int
        public let result: String?
    }

    /// Onde a figura para de empilhar a versão literal; o JavaScript de verdade vai a cerca de dez mil.
    public static let limit = 12

    public static func trace(_ form: Form, _ tokens: [String]) -> [Step] {
        var steps: [Step] = [], frames: [Frame] = []
        var at = 0
        func add(_ kind: Step.Kind, _ result: String? = nil) { steps.append(Step(kind: kind, frames: frames, position: at, result: result)) }
        switch form {
        case .literal:
            for i in 0..<limit { frames.append(Frame(id: i, at: 0)); add(.call) }
            add(.overflow)
        case .loop:
            frames = [Frame(id: 0, at: 0)]
            add(.call)
            frames[0].left = tokens[0]
            at = 1
            add(.read)
            while at < tokens.count {
                at += 2
                frames[0].left = "(\(frames[0].left!) \(tokens[at - 2]) \(tokens[at - 1]))"
                add(.combine)
            }
            let result = frames[0].left!
            frames = []
            add(.done, result)
        case .flipped:
            func expr() -> String {
                frames.append(Frame(id: frames.count, at: at))
                add(.call)
                let own = tokens[at]
                frames[frames.count - 1].left = own
                at += 1
                add(.read)
                var value = own
                if at < tokens.count {
                    let op = tokens[at]
                    at += 1
                    let right = expr()
                    value = "(\(own) \(op) \(right))"
                    frames[frames.count - 1].left = value
                    add(.combine)
                }
                frames.removeLast()
                if !frames.isEmpty { add(.giveBack, value) }
                return value
            }
            let result = expr()
            add(.done, result)
        }
        return steps
    }

    /// O valor de `a op b op c` com os parênteses que a forma põe.
    public static func value(_ form: Form, _ tokens: [String]) -> Int? {
        let numbers = tokens.compactMap(Int.init), signs = tokens.filter { Int($0) == nil }
        func apply(_ sign: String, _ a: Int, _ b: Int) -> Int { sign == "+" ? a + b : a - b }
        switch form {
        case .literal: return nil
        case .loop: return zip(signs, numbers.dropFirst()).reduce(numbers[0]) { apply($1.0, $0, $1.1) }
        case .flipped: return zip(signs, numbers).reversed().reduce(numbers.last!) { apply($1.0, $1.1, $0) }
        }
    }
}
