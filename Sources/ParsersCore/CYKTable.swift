import LearnCore

/// The CYK table for `S → S P | n`, `P → O S`, `O → "+"`, which is `S → S "+" S | n` in Chomsky
/// normal form. One cell per span; each one only consults smaller spans.
public struct CYKTable: Sendable {
    public struct Rule: Hashable, Sendable {
        public let lhs: String
        public let rhs: [String]
    }

    public static let rules = [
        Rule(lhs: "S", rhs: ["S", "P"]), Rule(lhs: "S", rhs: ["n"]),
        Rule(lhs: "P", rhs: ["O", "S"]), Rule(lhs: "O", rhs: ["+"]),
    ]

    public struct Cell: Hashable, Sendable {
        public let start: Int
        public let length: Int

        public init(start: Int, length: Int) {
            self.start = start
            self.length = length
        }
    }

    /// A split of the span in two, and the rules that match it.
    public struct Cut: Sendable, Hashable {
        public let left: Cell
        public let right: Cell
        public let rules: [Rule]
    }

    public let words: [String]
    /// How many derivations each symbol has in each cell. An absent symbol is zero.
    private var counts: [Cell: [String: Int]] = [:]
    private var tried: [Cell: [Cut]] = [:]

    public init(words: [String]) {
        self.words = words
        for cell in order {
            var found: [String: Int] = [:]
            if cell.length == 1 {
                for rule in Self.rules where rule.rhs == [words[cell.start]] { found[rule.lhs, default: 0] += 1 }
            } else {
                tried[cell] = (1..<cell.length).map { size in
                    let left = Cell(start: cell.start, length: size)
                    let right = Cell(start: cell.start + size, length: cell.length - size)
                    let rules = Self.rules.filter { rule in
                        rule.rhs.count == 2 && counts[left]?[rule.rhs[0]] != nil && counts[right]?[rule.rhs[1]] != nil
                    }
                    for rule in rules {
                        found[rule.lhs, default: 0] += (counts[left]?[rule.rhs[0]] ?? 0) * (counts[right]?[rule.rhs[1]] ?? 0)
                    }
                    return Cut(left: left, right: right, rules: rules)
                }
            }
            counts[cell] = found
        }
    }

    /// The cells in the order they are filled: from those of one token up to the one for the whole text.
    public var order: [Cell] {
        guard !words.isEmpty else { return [] }
        return (1...words.count).flatMap { length in (0...(words.count - length)).map { Cell(start: $0, length: length) } }
    }

    public func symbols(in cell: Cell) -> [String] { (counts[cell] ?? [:]).keys.sorted() }
    public func derivations(of symbol: String, in cell: Cell) -> Int { counts[cell]?[symbol] ?? 0 }
    public func cuts(of cell: Cell) -> [Cut] { tried[cell] ?? [] }

    public var root: Cell { Cell(start: 0, length: words.count) }
    public var accepted: Bool { derivations(of: "S", in: root) > 0 }
    /// The total number of cuts tried in the whole table: (n³ − n) / 6.
    public var cutCount: Int { tried.values.reduce(0) { $0 + $1.count } }

    /// The trees a cut yields: those of the left piece times those of the right one.
    public func trees(of cut: Cut) -> Int {
        cut.rules.reduce(0) { $0 + derivations(of: $1.rhs[0], in: cut.left) * derivations(of: $1.rhs[1], in: cut.right) }
    }

    /// What a cell says when it is filled, in short HTML. The cuts that work and the trees are
    /// different counts: with four operands, three cuts give five trees.
    public func message(for cell: Cell, _ language: AppLanguage) -> String {
        let symbols = symbols(in: cell), found = symbols.map(TraceText.code).joined(separator: ", ")
        if cell.length == 1 {
            let word = TraceText.code(words[cell.start])
            return symbols.isEmpty
                ? language.t("No rule produces \(word).", "Nenhuma regra produz \(word).")
                : language.t("Token \(cell.start) is \(word): \(found) produces it.", "O token \(cell.start) é \(word): \(found) o produz.")
        }
        let end = cell.start + cell.length - 1
        let cuts = cuts(of: cell), tried = language.many(cuts.count, "cut", "cuts", "corte", "cortes")
        let opening = language.t("Tokens \(cell.start) to \(end): \(tried)", "Tokens \(cell.start) a \(end): \(tried)")
        guard let symbol = symbols.first else { return opening + language.t(", and no rule fits.", ", e nenhuma regra serve.") }
        let good = cuts.count { !$0.rules.isEmpty }, trees = derivations(of: symbol, in: cell)
        if trees == 1 { return opening + language.t(". \(found) fits.", ". \(found) serve.") }
        return opening + language.t(", and \(good) of them \(good == 1 ? "works" : "work"): \(found) fits, with \(trees) trees in all.", ", e \(good) \(good == 1 ? "serve" : "servem"): dá \(found), com \(trees) árvores ao todo.")
    }
}
