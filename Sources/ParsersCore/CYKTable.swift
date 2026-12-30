import LearnCore

/// A tabela do CYK para `S → S P | n`, `P → O S`, `O → "+"`, que é `S → S "+" S | n` em forma
/// normal de Chomsky. Uma célula por trecho; cada uma só consulta trechos menores.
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

    /// Uma divisão do trecho em dois, e as regras que casam com ela.
    public struct Cut: Sendable, Hashable {
        public let left: Cell
        public let right: Cell
        public let rules: [Rule]
    }

    public let words: [String]
    /// Quantas derivações cada símbolo tem em cada célula. Símbolo ausente é zero.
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

    /// As células na ordem em que são preenchidas: das de um token até a do texto inteiro.
    public var order: [Cell] {
        guard !words.isEmpty else { return [] }
        return (1...words.count).flatMap { length in (0...(words.count - length)).map { Cell(start: $0, length: length) } }
    }

    public func symbols(in cell: Cell) -> [String] { (counts[cell] ?? [:]).keys.sorted() }
    public func derivations(of symbol: String, in cell: Cell) -> Int { counts[cell]?[symbol] ?? 0 }
    public func cuts(of cell: Cell) -> [Cut] { tried[cell] ?? [] }

    public var root: Cell { Cell(start: 0, length: words.count) }
    public var accepted: Bool { derivations(of: "S", in: root) > 0 }
    /// O total de cortes tentados na tabela inteira: (n³ − n) / 6.
    public var cutCount: Int { tried.values.reduce(0) { $0 + $1.count } }

    /// As árvores que um corte dá: as do pedaço da esquerda vezes as do da direita.
    public func trees(of cut: Cut) -> Int {
        cut.rules.reduce(0) { $0 + derivations(of: $1.rhs[0], in: cut.left) * derivations(of: $1.rhs[1], in: cut.right) }
    }

    /// O que uma casa diz quando é preenchida, em HTML curto. Os cortes que servem e as árvores são contas diferentes: com
    /// quatro operandos, três cortes dão cinco árvores.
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
