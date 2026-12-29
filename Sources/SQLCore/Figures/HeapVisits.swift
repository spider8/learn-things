/// Os caminhos até as 30.000 linhas de `usuario_id BETWEEN 1 AND 3000`, página a página, e o `BitmapAnd` do capítulo 14.
/// Quais páginas têm o quê sai de `EventosTable`; `AccessFigureTests` confere os totais no servidor.
public enum HeapVisits {
    public static let users = 1...3000
    /// Linhas pedidas, e quantas páginas da tabela cada caminho pede ao cache.
    public static let rows = 30_000
    public static let exact = 1003, lossy = 522, recheck = 58_218

    /// Quantas linhas pedidas cada página tem.
    public static let marked: [Int] = count { users.contains(EventosTable.user($0)) }
    public static let errors: [Int] = count { EventosTable.kind($0) == .erro }
    public static let lowUsers: [Int] = count { EventosTable.user($0) < 2000 }
    public static let both: [Int] = count { EventosTable.kind($0) == .erro && EventosTable.user($0) < 2000 }

    private static func count(_ fits: (Int) -> Bool) -> [Int] {
        let table = EventosTable.shared
        var pages = [Int](repeating: 0, count: table.pageCount)
        for id in 1...EventosTable.rows where fits(id) { pages[table.page(id)] += 1 }
        return pages
    }

    /// As páginas de cada linha de um usuário, na ordem em que o índice as entrega.
    public static func pages(ofUser user: Int) -> [Int] {
        (1...EventosTable.rows).filter { EventosTable.user($0) == user }.map(EventosTable.shared.page)
    }

    /// As páginas que perderam a posição das linhas. O servidor escolhe pela ordem interna do bitmap, que ele não mostra:
    /// aqui elas ficam espalhadas por igual, na quantidade medida.
    public static let vague: Set<Int> = Set((0..<lossy).map { $0 * EventosTable.shared.pageCount / lossy })
}

/// Os resumos de um BRIN de `eventos`: o menor e o maior valor de cada 128 páginas.
public struct BrinSummary: Sendable {
    public enum Column: String, CaseIterable, Sendable { case created = "criado_em", user = "usuario_id" }

    public struct Block: Sendable {
        public let pages: Range<Int>
        public let low, high: Int
        /// As linhas da faixa.
        public let ids: ClosedRange<Int>
    }

    public static let pagesPerRange = 128
    public let column: Column
    public let blocks: [Block]

    public init(_ column: Column) {
        self.column = column
        let table = EventosTable.shared
        blocks = stride(from: 0, to: table.pageCount, by: Self.pagesPerRange).map { first in
            let pages = first..<min(first + Self.pagesPerRange, table.pageCount)
            let ids = table.firsts[first]...table.rows(in: pages.upperBound - 1).upperBound
            let values = ids.map { Self.value(column, $0) }
            return Block(pages: pages, low: values.min()!, high: values.max()!, ids: ids)
        }
    }

    /// Minutos desde 1º de janeiro, ou o número do usuário.
    public static func value(_ column: Column, _ id: Int) -> Int { column == .created ? EventosTable.minutes(id) : EventosTable.user(id) }

    public struct Reading: Equatable, Sendable { public let blocks: [Int], pages: Int, rows: Int, discarded: Int }

    /// O que uma consulta por intervalo lê: toda faixa que toca o intervalo, inteira.
    public func reading(_ asked: Range<Int>) -> Reading {
        let hit = blocks.indices.filter { blocks[$0].low < asked.upperBound && blocks[$0].high >= asked.lowerBound }
        let read = hit.reduce(0) { $0 + blocks[$1].ids.count }
        let rows = hit.reduce(0) { $0 + blocks[$1].ids.count { asked.contains(Self.value(column, $0)) } }
        return Reading(blocks: hit, pages: hit.reduce(0) { $0 + blocks[$1].pages.count }, rows: rows, discarded: read - rows)
    }
}
