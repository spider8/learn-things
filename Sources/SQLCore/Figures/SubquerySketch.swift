import Foundation

/// A mesma tabelinha de cinco produtos, comparada com uma média calculada de três jeitos: uma vez por linha de
/// fora, uma vez só, ou uma vez por grupo e depois procurada.
package struct CorrelatedSketch: Sendable {
    package enum Mode: CaseIterable, Sendable { case correlated, once, grouped }

    package struct Row: Sendable, Equatable {
        package let id: Int, name: String, category: Int, price: Double
    }

    package struct Moment: Sendable {
        /// A linha de fora em exame, e quantas já foram decididas.
        package var outer: Int?
        package var judged = 0
        /// A de dentro roda neste passo, para esta categoria (nil: para a tabela toda).
        package var running = false
        package var category: Int?
        /// O valor contra o qual a linha é comparada.
        package var average: Double?
        package var runs = 0
        package var read = 0
    }

    package static let rows = [
        Row(id: 1, name: "Notebook Pro 14", category: 3, price: 8999),
        Row(id: 2, name: "Notebook Air 13", category: 3, price: 5499),
        Row(id: 3, name: "Notebook Gamer X", category: 3, price: 10999),
        Row(id: 21, name: "Estante de livros", category: 9, price: 689),
        Row(id: 22, name: "Sofá 3 lugares", category: 9, price: 3299),
    ]

    package let mode: Mode
    package init(_ mode: Mode) { self.mode = mode }

    package static func average(_ category: Int?) -> Double {
        let prices = rows.filter { category == nil || $0.category == category }.map(\.price)
        return prices.reduce(0, +) / Double(prices.count)
    }

    package func passes(_ row: Row) -> Bool { row.price > Self.average(mode == .once ? nil : row.category) }

    package var moments: [Moment] {
        let rows = Self.rows
        var now = Moment(), all = [now]
        if mode != .correlated {
            now.running = true
            now.average = mode == .once ? Self.average(nil) : nil
            now.runs = 1
            now.read = rows.count
            all.append(now)
            now.running = false
        }
        for (i, row) in rows.enumerated() {
            now.outer = i
            now.judged = i + 1
            now.category = mode == .once ? nil : row.category
            now.average = Self.average(now.category)
            if mode == .correlated {
                now.running = true
                now.runs += 1
                now.read += rows.count
            }
            all.append(now)
        }
        now.outer = nil
        now.running = false
        now.category = nil
        all.append(now)
        return all
    }

    package var sql: String {
        switch mode {
        case .correlated: "SELECT p.id FROM produtos p WHERE p.preco > (SELECT avg(q.preco) FROM produtos q WHERE q.categoria_id = p.categoria_id)"
        case .once: "SELECT p.id FROM produtos p WHERE p.preco > (SELECT avg(q.preco) FROM produtos q)"
        case .grouped: "SELECT p.id FROM produtos p JOIN (SELECT categoria_id, avg(preco) AS media FROM produtos GROUP BY categoria_id) m ON m.categoria_id = p.categoria_id WHERE p.preco > m.media"
        }
    }
}

/// Uma CTE sobre os 50 mil eventos do capítulo: quando ela vira uma etapa à parte, e quanto se lê em cada caso.
package struct FenceSketch: Sendable {
    package enum Keyword: String, CaseIterable, Sendable { case none = "", materialized = "MATERIALIZED", not = "NOT MATERIALIZED" }
    package enum Reason: Sendable { case asked, volatile, twice, once, refused }

    package let twice: Bool, keyword: Keyword, volatile: Bool

    package init(twice: Bool, keyword: Keyword, volatile: Bool) {
        self.twice = twice
        self.keyword = keyword
        self.volatile = volatile
    }

    package static let table = 50_000
    /// As linhas dos usuários 42 e 7.
    package static let matches = [60, 20]

    package var reason: Reason {
        if keyword == .materialized { return .asked }
        if volatile { return .volatile }
        if keyword == .not { return .refused }
        return twice ? .twice : .once
    }

    /// A CTE é calculada inteira antes de alguém filtrar.
    package var fenced: Bool { reason == .asked || reason == .volatile || reason == .twice }

    package var pages: Int { fenced ? 368 : twice ? 67 : 45 }
    package var stored: Int? { fenced ? volatile ? 3580 : 3246 : nil }
    package var kept: [Int] { twice ? Self.matches : [Self.matches[0]] }

    package var cte: String { "WITH e AS \(keyword == .none ? "" : keyword.rawValue + " ")(SELECT *\(volatile ? ", random() AS r" : "") FROM eventos)" }
    package var main: String {
        twice
            ? "SELECT a.id, b.id FROM e a JOIN e b ON b.criado_em::date = a.criado_em::date WHERE a.usuario_id = 42 AND b.usuario_id = 7"
            : "SELECT * FROM e WHERE usuario_id = 42"
    }
}
