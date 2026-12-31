import LearnCore

/// Incremental reparsing of a line of calls, `f(1, 2); g(3); h(4 + 5);`, with a real LR parser: the
/// input of the second parse is the subtrees of the first, and each one only goes in whole if its
/// text, the parser state and the following token are the same. It is the "state-matching" test
/// Wagner and Graham describe (TOPLAS 1998, section 4.1).
public struct IncrementalReparse: Sendable {
    /// `s'` is the augmented rule. Those whose names start with `_` build lists and don't become nodes.
    public static let grammar: [[String]] = [
        ["S'", "program"],
        ["program", "_list"],
        ["_list", "_list", "statement"], ["_list", "statement"],
        ["statement", "call", ";"],
        ["call", "id", "(", "_args", ")"],
        ["_args", "_args", ",", "expr"], ["_args", "expr"],
        ["expr", "expr", "+", "num"], ["expr", "num"],
    ]

    public struct Token: Sendable, Hashable {
        public let term: String
        public let text: String
        public let start: Int
    }

    /// A node that shows in the drawing. Punctuation and lists are left out.
    public struct Node: Sendable, Identifiable {
        public let id: Int
        public let label: String
        /// The color category, as in `GuideTree.kind`.
        public let kind: String
        public let children: [Node]

        public var subtreeCount: Int { 1 + children.reduce(0) { $0 + $1.subtreeCount } }
        public var ids: [Int] { [id] + children.flatMap(\.ids) }
        /// `h(4 + 5)`, for the screen reader and the tests.
        public var outline: String { children.isEmpty ? label : "\(label)(\(children.map(\.outline).joined(separator: " ")))" }
    }

    public enum Answer: Sendable, Hashable {
        case yes, no
        /// A leaf has no reduction inside: only the text matters.
        case notAsked
    }

    public struct Step: Sendable {
        public enum Kind: Sendable { case start, reuse, open, drop, scan, build, done }
        public let kind: Kind
        /// The old node in question; nil in steps that only create a node.
        public let candidate: Int?
        public let sameText: Answer
        public let sameState: Answer
        public let sameNext: Answer
        /// The new node born in this step.
        public let built: Int?
        /// The old nodes already placed in the new tree and those created so far.
        public let reused: Set<Int>
        public let rebuilt: Set<Int>
        /// Short HTML, with <code>.
        public let message: String
    }

    public let before: Node
    /// The new tree; reused nodes have the same id as in `before`.
    public let after: Node
    public let steps: [Step]
    public let oldTokens: [Token]
    public let newTokens: [Token]
    /// The indices of `newTokens` that the edit brought.
    public let edited: Range<Int>

    public var reusedCount: Int { steps.last?.reused.count ?? 0 }
    public var rebuiltCount: Int { steps.last?.rebuilt.count ?? 0 }

    public struct Failure: Error { public let message: String }

    public init(old: String, new: String, table: ParserTables, language: AppLanguage) throws {
        oldTokens = try Self.lex(old, language).tokens
        let read = try Self.lex(new, language)
        newTokens = read.tokens
        var first = Driver(table: table, language: language)
        let oldRoot = try first.parse(tokens: oldTokens)
        // What didn't change at the start and at the end; the rest is the edit.
        let prefix = zip(oldTokens, newTokens).prefix { $0.term == $1.term && $0.text == $1.text }.count
        let suffix = zip(oldTokens.dropFirst(prefix).reversed(), newTokens.dropFirst(prefix).reversed())
            .prefix { $0.term == $1.term && $0.text == $1.text }.count
        edited = prefix..<(newTokens.count - suffix)
        var second = Driver(table: table, language: language, nextID: first.nextID)
        let newRoot = try second.reparse(
            oldRoot, tokens: newTokens, closed: read.closed,
            edit: Edit(old: prefix..<(oldTokens.count - suffix), new: edited, shift: newTokens.count - oldTokens.count, oldEnd: oldTokens.count)
        )
        before = oldRoot.node
        after = newRoot.node
        steps = second.steps
    }

    /// `/*` without `*/` takes the rest of the text, and `closed` reports that.
    private static func lex(_ source: String, _ language: AppLanguage) throws -> (tokens: [Token], closed: Bool) {
        var tokens: [Token] = [], closed = true
        let chars = Array(source)
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if c.isWhitespace { i += 1; continue }
            if c == "/", i + 1 < chars.count, chars[i + 1] == "*" {
                i += 2
                while i < chars.count, !(chars[i] == "*" && i + 1 < chars.count && chars[i + 1] == "/") { i += 1 }
                closed = i < chars.count
                i += 2
                continue
            }
            var j = i + 1
            if c.isASCII, c.isNumber {
                while j < chars.count, chars[j].isASCII, chars[j].isNumber { j += 1 }
                tokens.append(Token(term: "num", text: String(chars[i..<j]), start: i))
            } else if c.isASCII, c.isLetter {
                while j < chars.count, chars[j].isASCII, chars[j].isLetter || chars[j].isNumber { j += 1 }
                tokens.append(Token(term: "id", text: String(chars[i..<j]), start: i))
            } else if "(),;+".contains(c) {
                tokens.append(Token(term: String(c), text: String(c), start: i))
            } else {
                throw Failure(message: language.t("Unexpected character “\(c)”.", "Caractere inesperado “\(c)”."))
            }
            i = j
        }
        return (tokens, closed)
    }
}

/// The edit in token indices: the old span, the new one that took its place and how far the rest moved.
private struct Edit {
    let old: Range<Int>
    let new: Range<Int>
    let shift: Int
    let oldEnd: Int

    /// Is old token `index` still in the new text?
    func keeps(_ index: Int) -> Bool { !old.contains(index) }

    /// The index in the new text of a token that stayed. The end of input counts as a token.
    func moved(_ index: Int) -> Int { index < old.lowerBound ? index : index + shift }

    /// The old span was touched: it lost a token, or gained one in the middle.
    func touches(_ range: Range<Int>) -> Bool {
        old.isEmpty ? old.lowerBound > range.lowerBound && old.lowerBound < range.upperBound : old.overlaps(range)
    }

    /// The token that came after the span still comes after it.
    func keepsNext(after range: Range<Int>) -> Bool {
        let next = range.upperBound
        guard keeps(next) else { return false }
        return moved(next) == moved(range.upperBound - 1) + 1
    }
}

/// A concrete tree node: keeps the state the parser was in when it started reading it.
private final class Concrete {
    let id: Int
    let symbol: String
    let text: String
    let children: [Concrete]
    let state: Int
    let tokens: Range<Int>

    init(id: Int, symbol: String, text: String, children: [Concrete], state: Int, tokens: Range<Int>) {
        self.id = id
        self.symbol = symbol
        self.text = text
        self.children = children
        self.state = state
        self.tokens = tokens
    }

    var isLeaf: Bool { children.isEmpty }
    /// An `expr` of a single number is the number itself in the drawing.
    var isDrawn: Bool {
        switch symbol {
        case "id", "num", "program", "statement", "call": true
        case "expr": children.count > 1
        default: false
        }
    }

    var drawn: [Concrete] { children.flatMap { $0.isDrawn ? [$0] : $0.drawn } }

    /// The drawn nodes from here down, this one included.
    var drawnIDs: Set<Int> { Set((isDrawn ? [id] : []) + drawn.flatMap(\.drawnIDs)) }

    var node: IncrementalReparse.Node {
        let (label, kind): (String, String) = switch symbol {
        case "program": ("program", "nt")
        case "statement": ("statement", "kw")
        case "call": ("call", "id")
        case "expr": ("+", "op")
        case "num": (text, "num")
        default: (text, "id")
        }
        return .init(id: id, label: label, kind: kind, children: drawn.map(\.node))
    }
}

/// The LR loop, with and without an old tree to reuse.
private struct Driver {
    let table: ParserTables
    let language: AppLanguage
    var nextID = 0
    var steps: [IncrementalReparse.Step] = []

    private var stack: [(state: Int, node: Concrete?)] = [(0, nil)]
    private var reused: Set<Int> = []
    private var rebuilt: Set<Int> = []
    private var recording = false

    init(table: ParserTables, language: AppLanguage, nextID: Int = 0) {
        self.table = table
        self.language = language
        self.nextID = nextID
    }

    private var state: Int { stack[stack.count - 1].state }

    mutating func parse(tokens: [IncrementalReparse.Token]) throws -> Concrete {
        guard !tokens.isEmpty else { return empty() }
        for (i, token) in tokens.enumerated() {
            try reduceAll(before: token.term, shown: token.text)
            push(leaf(token, at: i))
        }
        return try finish()
    }

    /// A text with no statement at all: the grammar requires at least one, and here the drawing has
    /// just the root.
    private mutating func empty() -> Concrete {
        let node = Concrete(id: nextID, symbol: "program", text: "", children: [], state: 0, tokens: 0..<0)
        nextID += 1
        rebuilt.insert(node.id)
        return node
    }

    // MARK: - With the old tree

    mutating func reparse(_ old: Concrete, tokens: [IncrementalReparse.Token], closed: Bool, edit: Edit) throws -> Concrete {
        recording = true
        note(.start, t(
            "The input of the new parse is the old tree. Each subtree is asked three questions, from the root down.",
            "A entrada da nova análise é a árvore antiga. Cada subárvore responde a três perguntas, da raiz para baixo."
        ))
        guard !tokens.isEmpty else {
            let node = empty()
            note(.done, built: node.id, closed
                ? t("The new text has no token at all, so nothing of the old tree can be reused.",
                    "O texto novo não tem token nenhum, então nada da árvore antiga pode ser reaproveitado.")
                : t("The comment never closes, so the lexer hands over no token at all. Nothing of the old tree can be reused.",
                    "O comentário não fecha, então o lexer não entrega token nenhum. Nada da árvore antiga pode ser reaproveitado."))
            return node
        }
        var queue = [old]
        var inserted = false
        func isDue(_ node: Concrete) -> Bool { !inserted && node.tokens.lowerBound >= edit.old.lowerBound }
        while let node = queue.first {
            if isDue(node) {
                try scan(edit.new, of: tokens)
                inserted = true
            }
            queue.removeFirst()
            if try !take(node, edit: edit, tokens: tokens) { queue.insert(contentsOf: node.children, at: 0) }
        }
        if !inserted { try scan(edit.new, of: tokens) }
        let root = try finish()
        note(.done, t(
            "Done: \(language.many(reused.count, "node", "nodes", "nó", "nós")) came from the old tree and \(rebuilt.count) \(rebuilt.count == 1 ? "is" : "are") new.",
            "Pronto: \(language.many(reused.count, "node", "nodes", "nó veio", "nós vieram")) da árvore antiga e \(rebuilt.count) \(rebuilt.count == 1 ? "é novo" : "são novos")."
        ))
        return root
    }

    /// The tokens the edit brought, read one by one.
    private mutating func scan(_ range: Range<Int>, of tokens: [IncrementalReparse.Token]) throws {
        for i in range {
            try reduceAll(before: tokens[i].term, shown: tokens[i].text)
            let node = leaf(tokens[i], at: i)
            push(node)
            if node.isDrawn {
                note(.scan, built: node.id, t("\(code(tokens[i].text)) is new text: the lexer hands over a new token.", "\(code(tokens[i].text)) é texto novo: o lexer entrega um token novo."))
            }
        }
    }

    /// Puts the whole subtree on the stack, if it can. Returns false when it has to be opened up.
    private mutating func take(_ node: Concrete, edit: Edit, tokens: [IncrementalReparse.Token]) throws -> Bool {
        let touched = edit.touches(node.tokens)
        guard !node.isLeaf else {
            guard !touched else {
                if node.isDrawn { note(.drop, candidate: node.id, text: .no, t("\(code(node.text)) was replaced by the edit: it doesn't come back.", "\(code(node.text)) foi trocado pela edição: não volta.")) }
                return true
            }
            try reduceAll(before: node.symbol, shown: node.text)
            push(moved(node, by: edit))
            reuse(node)
            if node.isDrawn {
                note(.reuse, candidate: node.id, text: .yes, t(
                    "\(code(node.text)) is a leaf with the same text. It has no reduction inside to redo, so the text is all that matters.",
                    "\(code(node.text)) é uma folha com o mesmo texto. Não há redução dentro dela para refazer, então só o texto importa."
                ))
            }
            return true
        }
        // The subtree's first token may still call for reducing what is on the stack.
        if !touched { try reduceAll(before: firstTerm(node), shown: firstText(node)) }
        let sameState = node.state == state
        let sameNext = edit.keepsNext(after: node.tokens)
        let fits = !touched && sameState && sameNext
        if fits {
            push(moved(node, by: edit))
            reuse(node)
        }
        guard node.isDrawn else {
            // A list or an `expr` of a single number doesn't show: the ones inside are what go into
            // the drawing.
            if fits {
                for child in node.drawn {
                    note(.reuse, candidate: child.id, text: .yes, state: .yes, next: .yes, t(
                        "\(title(child)): same text, same state, same next token. It comes in as it is.",
                        "\(title(child)): mesmo texto, mesmo estado, mesmo token seguinte. Entra como está."
                    ))
                }
            }
            return fits
        }
        let name = title(node)
        if touched {
            note(.open, candidate: node.id, text: .no, t(
                "\(name): the edit is inside it. Open it and ask its children.",
                "\(name): a edição está aqui dentro. Abrir e perguntar aos filhos."
            ))
        } else if !sameNext {
            note(.open, candidate: node.id, text: .yes, state: sameState ? .yes : .no, next: .no, t(
                "\(name): the text is the same, but the token after it changed, and that token is what told the parser to reduce. Open it.",
                "\(name): o texto é o mesmo, mas o token depois dele mudou, e foi esse token que mandou o parser reduzir. Abrir."
            ))
        } else if !sameState {
            note(.open, candidate: node.id, text: .yes, state: .no, next: .yes, t(
                "\(name): the parser was in state \(node.state) when it read this, and now it's in \(state). Open it.",
                "\(name): o parser estava no estado \(node.state) quando leu isto, e agora está no \(state). Abrir."
            ))
        } else {
            let count = node.drawnIDs.count
            note(.reuse, candidate: node.id, text: .yes, state: .yes, next: .yes, t(
                "\(name): same text, same state \(node.state), same next token. \(count == 1 ? "The node comes in whole" : "All \(count) nodes come in at once").",
                "\(name): mesmo texto, mesmo estado \(node.state), mesmo token seguinte. \(count == 1 ? "O nó entra inteiro" : "Os \(count) nós entram de uma vez")."
            ))
        }
        return fits
    }

    /// The same subtree, with the new text's token indices. The id is what identifies it.
    private func moved(_ node: Concrete, by edit: Edit) -> Concrete {
        let start = edit.moved(node.tokens.lowerBound)
        return Concrete(
            id: node.id, symbol: node.symbol, text: node.text, children: node.children.map { moved($0, by: edit) },
            state: node.state, tokens: start..<(start + node.tokens.count)
        )
    }

    private mutating func reuse(_ node: Concrete) { reused.formUnion(node.drawnIDs) }

    // MARK: - The LR loop

    private mutating func leaf(_ token: IncrementalReparse.Token, at index: Int) -> Concrete {
        defer { nextID += 1 }
        let node = Concrete(id: nextID, symbol: token.term, text: token.text, children: [], state: state, tokens: index..<(index + 1))
        if node.isDrawn { rebuilt.insert(node.id) }
        return node
    }

    private mutating func push(_ node: Concrete) {
        let target = table.goto[state][node.symbol] ?? table.action[state][node.symbol]?.to ?? 0
        stack.append((target, node))
    }

    private mutating func reduceAll(before term: String, shown: String) throws {
        while let action = table.action[state][term], action.type == .reduce { reduce(table.rules[action.rule ?? 0]) }
        guard table.action[state][term] != nil else {
            throw IncrementalReparse.Failure(message: t("Syntax error at “\(shown)”: the figure needs text that parses.", "Erro de sintaxe em “\(shown)”: a figura precisa de um texto que passe na análise."))
        }
    }

    private mutating func reduce(_ rule: ProductionRule) {
        let children = stack.suffix(rule.rhs.count).compactMap(\.node)
        stack.removeLast(rule.rhs.count)
        let node = Concrete(
            id: nextID, symbol: rule.lhs, text: "", children: children, state: state,
            tokens: (children.first?.tokens.lowerBound ?? 0)..<(children.last?.tokens.upperBound ?? 0)
        )
        nextID += 1
        push(node)
        guard node.isDrawn else { return }
        rebuilt.insert(node.id)
        if recording {
            note(.build, built: node.id, t("The parser reduces and builds a new \(title(node)).", "O parser reduz e monta \(rule.lhs == "call" ? "uma" : "um") \(title(node)) \(rule.lhs == "call" ? "nova" : "novo")."))
        }
    }

    private mutating func finish() throws -> Concrete {
        while let action = table.action[state]["$"], action.type == .reduce { reduce(table.rules[action.rule ?? 0]) }
        guard table.action[state]["$"]?.type == .accept, let root = stack.last?.node else {
            throw IncrementalReparse.Failure(message: t("The text ends in the middle of a statement.", "O texto acaba no meio de um comando."))
        }
        return root
    }

    // MARK: - Text

    private func firstTerm(_ node: Concrete) -> String { node.children.first.map(firstTerm) ?? node.symbol }
    private func firstText(_ node: Concrete) -> String { node.children.first.map(firstText) ?? node.text }
    private func t(_ en: String, _ pt: String) -> String { language.t(en, pt) }
    private func code(_ text: String) -> String { TraceText.code(text) }
    private func title(_ node: Concrete) -> String { code(node.node.label) }

    private mutating func note(
        _ kind: IncrementalReparse.Step.Kind, candidate: Int? = nil,
        text: IncrementalReparse.Answer = .notAsked, state: IncrementalReparse.Answer = .notAsked, next: IncrementalReparse.Answer = .notAsked,
        built: Int? = nil, _ message: String
    ) {
        guard recording else { return }
        steps.append(.init(
            kind: kind, candidate: candidate, sameText: text, sameState: state, sameNext: next, built: built,
            reused: reused, rebuilt: rebuilt, message: message
        ))
    }
}
