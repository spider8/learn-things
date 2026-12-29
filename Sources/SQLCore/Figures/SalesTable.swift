/// `vendas` do capítulo 16, linha a linha, pelas mesmas contas da carga.
public enum SalesTable {
    public static let rows = 120_000, users = 20_000, pages = 1023

    public static func cents(_ id: Int) -> Int { 1000 + (id * 7907) % 50_000 }

    public static func status(_ id: Int) -> String { id % 23 == 0 ? "cancelada" : id > 117_000 ? "pendente" : "entregue" }

    public static func partner(_ id: Int) -> Bool { id % 100 != 0 && id % 50 == 1 }

    /// Segundos desde o começo de 2025. Três vendas dividem cada instante.
    public static func instant(_ id: Int) -> Int { id / 3 * 786 }
}

/// Uma página funda da lista, com o índice `(criado_em, id)`: quantas páginas de 8 KB cada forma lê.
/// Medido no servidor; `OptimizationFigureTests` mede de novo.
public struct DeepPage: Sendable {
    public enum Form: CaseIterable, Sendable { case offset, keyset, expandedOr }

    public static let size = 20
    /// Quantas linhas vêm antes da página pedida.
    public let depth: Int
    private let fromStart, seek: Int

    public static let all = [(0, 4, 4), (1000, 16, 4), (5000, 69, 4), (10_000, 135, 4), (25_000, 333, 5), (50_000, 657, 4), (75_000, 978, 4), (100_000, 1298, 4)]
        .map { DeepPage(depth: $0.0, fromStart: $0.1, seek: $0.2) }

    public func pages(_ form: Form) -> Int { form == .keyset ? seek : fromStart }
    /// As linhas pelas quais o scan passa.
    public func rows(_ form: Form) -> Int { form == .keyset ? Self.size : depth + Self.size }
    public var number: Int { depth / Self.size + 1 }
}

/// A virada da primeira para a segunda página, da mais nova para a mais velha, de cinco em cinco, com uma venda
/// que chega entre as duas leituras.
public struct PageTurn: Sendable {
    public enum Cursor: CaseIterable, Sendable { case offset, keyset, onlyTime }

    public struct Sale: Identifiable, Equatable, Sendable {
        public let id, instant: Int
    }

    public static let size = 5
    /// A venda nova chega dez minutos depois da última.
    public static let arriving = Sale(id: SalesTable.rows + 1, instant: SalesTable.instant(SalesTable.rows) + 600)

    public let before: [Sale]
    public let first, second: [Int]

    public init(_ cursor: Cursor) {
        before = (0..<12).map { Sale(id: SalesTable.rows - $0, instant: SalesTable.instant(SalesTable.rows - $0)) }
        let last = before[Self.size - 1], after = [Self.arriving] + before
        first = before.prefix(Self.size).map(\.id)
        second = switch cursor {
        case .offset: after.dropFirst(Self.size).prefix(Self.size).map(\.id)
        case .keyset: after.filter { ($0.instant, $0.id) < (last.instant, last.id) }.prefix(Self.size).map(\.id)
        case .onlyTime: after.filter { $0.instant < last.instant }.prefix(Self.size).map(\.id)
        }
    }

    public var repeated: [Int] { second.filter(first.contains) }
    /// As vendas que ficaram entre as duas páginas sem sair em nenhuma.
    public var lost: [Int] { before.map(\.id).filter { !first.contains($0) && !second.contains($0) && $0 > second.last! } }
}

/// Um `ORDER BY … LIMIT` com filtro: em que posição da ordem do índice estão as linhas que passam.
public struct FilteredTopN: Sendable {
    public enum Case: CaseIterable, Sendable { case rare, atTheEnd, rightIndex }

    /// As posições, a partir de 1, na ordem em que o índice é lido.
    public let positions: [Int]
    public let entries: Int

    public init(_ example: Case) {
        let ids = 1...SalesTable.rows
        let rare = { SalesTable.partner($0) && SalesTable.status($0) == "cancelada" }
        switch example {
        case .rare:
            // De trás para a frente: do maior total para o menor, e nos empates da última linha do arquivo para a primeira.
            let order = ids.sorted { (SalesTable.cents($0), $0) > (SalesTable.cents($1), $1) }
            positions = order.indices.filter { rare(order[$0]) }.map { $0 + 1 }
            entries = SalesTable.rows
        case .atTheEnd:
            positions = ids.filter { SalesTable.status($0) == "pendente" }
            entries = SalesTable.rows
        case .rightIndex:
            entries = ids.count(where: rare)
            positions = Array(1...entries)
        }
    }

    public func walked(limit: Int) -> Int { positions[limit - 1] }
    /// Quantas entradas seriam, com as linhas espalhadas por igual: a conta do planner.
    public func expected(limit: Int) -> Int { Int((Double(limit) * Double(entries) / Double(positions.count)).rounded()) }
}

/// Apagar usuários sem vendas: o `DELETE` e o gatilho da chave estrangeira, em milissegundos (medianas de sete rodadas).
public struct ParentDelete: Sendable {
    public let rows: Int
    public let own: Double
    private let scanning, seeking: Double

    public static let all = [(1, 0.01, 2.5, 0.03), (10, 0.01, 27, 0.04), (100, 0.04, 248, 0.34), (1000, 0.3, 2477, 3.4), (5000, 1.4, 12_909, 17.3)]
        .map { ParentDelete(rows: $0.0, own: $0.1, scanning: $0.2, seeking: $0.3) }

    public func trigger(indexed: Bool) -> Double { indexed ? seeking : scanning }
    /// As páginas de `vendas`, ou do índice dela, lidas em cada verificação.
    public static func pagesPerCheck(indexed: Bool) -> Int { indexed ? 2 : SalesTable.pages }
}

/// As vendas de N usuários, de três jeitos: as idas e voltas e o tempo dentro do banco, em milissegundos.
public struct RoundTrips: Sendable {
    public enum Way: CaseIterable, Sendable { case loop, batch, join }

    public let users: Int
    private let work: [Way: Double]

    public static let all = [(10, 0.08, 0.05, 0.08), (500, 4.7, 1.4, 5.2), (2000, 13, 3.5, 7.7)]
        .map { RoundTrips(users: $0.0, work: [.loop: $0.1, .batch: $0.2, .join: $0.3]) }

    /// A lista de usuários é uma ida. No laço, cada um deles é mais uma; no lote, todos são a segunda.
    public func trips(_ way: Way) -> Int { way == .loop ? users + 1 : way == .batch ? 2 : 1 }
    public func database(_ way: Way) -> Double { work[way]! }
    public func network(_ way: Way, trip: Double) -> Double { Double(trips(way)) * trip }
    public func total(_ way: Way, trip: Double) -> Double { database(way) + network(way, trip: trip) }
}

/// O relatório das canceladas do parceiro, antes e depois do índice, com os quatro números que se leem num plano.
public struct ReportPlan: Sendable {
    public struct Line: Identifiable, Sendable {
        public let id: Int
        public let depth: Int
        public let text: String
        /// O que esta linha responde.
        public let answers: Set<Question>
    }

    public enum Question: Int, CaseIterable, Sendable { case time, waste, buffers, estimate }

    public let lines: [Line]
    public let milliseconds: Double
    public let discarded, pages, estimated, found: Int

    private init(_ lines: [(Int, String, Set<Question>)], ms: Double, discarded: Int, pages: Int) {
        self.lines = lines.enumerated().map { Line(id: $0, depth: $1.0, text: $1.1, answers: $1.2) }
        (milliseconds, self.discarded, self.pages, estimated, found) = (ms, discarded, pages, 105, 104)
    }

    public static let before = ReportPlan([
        (0, "Seq Scan on vendas", [.time]),
        (1, "cost=0.00..2823.00 rows=105", [.estimate]),
        (1, "actual time=0.036..5.286 rows=104.00 loops=1", [.time, .estimate]),
        (1, "Rows Removed by Filter: 119896", [.waste]),
        (1, "Buffers: shared hit=1023", [.buffers]),
    ], ms: 5.3, discarded: 119_896, pages: 1023)

    public static let after = ReportPlan([
        (0, "Bitmap Heap Scan on vendas", [.time]),
        (1, "cost=5.37..313.15 rows=105", [.estimate]),
        (1, "actual time=0.033..0.139 rows=104.00 loops=1", [.time, .estimate]),
        (1, "Heap Blocks: exact=104", [.waste]),
        (1, "Buffers: shared hit=106", [.buffers]),
    ], ms: 0.16, discarded: 0, pages: 106)
}
