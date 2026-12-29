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
}
