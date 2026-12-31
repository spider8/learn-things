/// Uma CTE recursiva rodada a rodada: o que cada uma lê (a working table) e as linhas que produz.
package struct RecursionSketch: Sendable {
    package enum Mode: String, CaseIterable, Sendable { case tree, union, unionAll, unionLevel, cycle }

    package struct Row: Hashable, Identifiable, Sendable {
        package let id: Int
        package let node: String
        /// A coluna `level`, começando em 1; no `CYCLE`, também o caminho até a linha.
        package let level: Int
        let path: [String]
        /// Já estava no resultado, e o `UNION` a descartou.
        package let duplicate: Bool
        /// O `CYCLE` marcou: sai no resultado e não volta para a working table.
        package let inCycle: Bool
    }

    package struct Round: Sendable {
        package let read: [Row]
        package let produced: [Row]
        /// O que vai para o resultado, e o que a rodada seguinte lê.
        package var added: [Row] { produced.filter { !$0.duplicate } }
        package var next: [Row] { added.filter { !$0.inCycle } }
    }

    package let mode: Mode
    package let rounds: [Round]
    /// Parou porque a figura desistiu, e não porque a working table esvaziou.
    package let endless: Bool

    /// - limit: a última rodada que a figura mostra de uma recursão sem fim.
    package init(_ mode: Mode, limit: Int = 8) {
        self.mode = mode
        let edges = mode == .tree ? Self.categories : Self.packages
        let start = mode == .tree ? ["Eletrônicos"] : edges.filter { $0.from == "app" }.map(\.to)
        var seen: Set<String> = []
        func make(_ found: [(node: String, level: Int, path: [String])], round: Int) -> [Row] {
            found.enumerated().map { i, row in
                // O `UNION` compara a linha inteira: com a coluna `level`, o mesmo nó em outro nível é outra linha.
                let key = mode == .unionLevel ? "\(row.node) \(row.level)" : row.node
                let old = (mode == .union || mode == .unionLevel) && !seen.insert(key).inserted
                return Row(id: round * 100 + i, node: row.node, level: row.level, path: row.path + [row.node],
                           duplicate: old, inCycle: mode == .cycle && row.path.contains(row.node))
            }
        }
        var rounds = [Round(read: [], produced: make(start.map { ($0, 1, []) }, round: 0))]
        while let last = rounds.last, !last.next.isEmpty, rounds.count <= limit {
            let found = last.next.flatMap { row in edges.filter { $0.from == row.node }.map { (node: $0.to, level: row.level + 1, path: row.path) } }
            rounds.append(Round(read: last.next, produced: make(found, round: rounds.count)))
        }
        self.rounds = rounds
        endless = !rounds.last!.next.isEmpty
    }

    package func result(through round: Int) -> [Row] { rounds.prefix(round + 1).flatMap(\.added) }

    // MARK: Os dados do capítulo 7

    package static let categories: [(from: String, to: String)] = [
        ("Eletrônicos", "Computadores"), ("Computadores", "Notebooks"), ("Computadores", "Periféricos"),
        ("Eletrônicos", "Celulares"), ("Eletrônicos", "Áudio"),
    ]
    package static let packages: [(from: String, to: String)] = [
        ("app", "web"), ("app", "db"), ("web", "http"), ("web", "template"), ("http", "net"),
        ("db", "net"), ("template", "util"), ("util", "log"), ("log", "util"), ("net", "log"),
    ]

    /// A consulta do modo, em linhas: a âncora é a parte 0, o operador a 1, o termo recursivo a 2.
    package static func query(_ mode: Mode) -> [(part: Int?, text: String)] {
        let level = mode == .unionLevel || mode == .cycle
        let head: [(Int?, String)] = mode == .tree ? [
            (nil, "WITH RECURSIVE sub AS ("), (0, "  SELECT id, name FROM categories"), (0, "  WHERE id = 1"), (1, "  UNION ALL"),
            (2, "  SELECT c.id, c.name"), (2, "  FROM sub s JOIN categories c"), (2, "    ON c.parent_id = s.id"),
        ] : [
            (nil, "WITH RECURSIVE d(dep\(level ? ", level" : "")) AS ("), (0, "  SELECT depends_de\(level ? ", 1" : "")"), (0, "  FROM dependencies WHERE package = 'app'"),
            (1, "  UNION" + (mode == .unionAll || mode == .cycle ? " ALL" : "")),
            (2, "  SELECT x.depends_de\(level ? ", d.level + 1" : "")"), (2, "  FROM d JOIN dependencies x"), (2, "    ON x.package = d.dep"),
        ]
        return head + (mode == .cycle ? [(1, ") CYCLE dep SET in_cycle USING path")] : [(nil, ")")]) + [(nil, "SELECT * FROM \(mode == .tree ? "sub" : "d");")]
    }
}
