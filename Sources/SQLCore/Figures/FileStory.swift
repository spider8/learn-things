/// As páginas do arquivo de `vac2` (capítulo 19) depois de cada comando. `HeapPageTests` as conta no servidor.
public struct FileStory: Sendable {
    public enum Ending: String, CaseIterable, Sendable { case insert, full }

    /// O que uma página guarda: a fração viva e a morta. O resto é espaço livre.
    public struct Page: Equatable, Sendable {
        public var live: Double
        public var dead: Double = 0
        public var isEmpty: Bool { live == 0 && dead == 0 }
    }

    public struct Step: Sendable {
        public let sql: String
        public let pages: [Page]
        /// O arquivo novo do `VACUUM FULL`, enquanto os dois existem.
        public var copy: [Page] = []
        public var locked = false
        public var empty: Int { pages.count(where: \.isEmpty) }
    }

    public static let rowsPerPage = 58
    public let steps: [Step]

    public init(_ ending: Ending) {
        // As linhas são gravadas em ordem: a de `id` n mora na página (n - 1) / 58.
        func pages(_ count: Int, alive: (Int) -> Bool, dead: (Int) -> Bool = { _ in false }) -> [Page] {
            (0..<count).map { page in
                let ids = (page * Self.rowsPerPage + 1)...min((page + 1) * Self.rowsPerPage, 20_000)
                let live = ids.count(where: alive), gone = ids.count(where: dead)
                return Page(live: Double(live) / Double(Self.rowsPerPage), dead: Double(gone) / Double(Self.rowsPerPage))
            }
        }
        let middle = { (id: Int) in id > 10_000 && id <= 15_000 }
        let cut = pages(259, alive: middle)
        var steps = [
            Step(sql: "INSERT … SELECT … generate_series(1, 20000)", pages: pages(345, alive: { _ in true })),
            Step(sql: "DELETE FROM vac2 WHERE id > 15000", pages: pages(345, alive: { $0 <= 15_000 }, dead: { $0 > 15_000 })),
            Step(sql: "VACUUM vac2", pages: pages(259, alive: { $0 <= 15_000 })),
            Step(sql: "DELETE FROM vac2 WHERE id <= 10000", pages: pages(259, alive: middle, dead: { $0 <= 10_000 })),
            Step(sql: "VACUUM vac2", pages: cut),
        ]
        switch ending {
        case .insert:
            // O mapa de espaço livre devolve as páginas do começo: 5.000 linhas enchem 87 das 172 vazias.
            var filled = cut
            var left = 5000
            for i in filled.indices where filled[i].isEmpty && left > 0 {
                filled[i].live = Double(min(left, Self.rowsPerPage)) / Double(Self.rowsPerPage)
                left -= Self.rowsPerPage
            }
            steps.append(Step(sql: "INSERT … SELECT … generate_series(20001, 25000)", pages: filled))
        case .full:
            let copy = (0..<87).map { Page(live: $0 < 86 ? 1 : Double(5000 - 86 * Self.rowsPerPage) / Double(Self.rowsPerPage)) }
            steps.append(Step(sql: "VACUUM FULL vac2", pages: cut, copy: copy, locked: true))
            steps.append(Step(sql: "VACUUM FULL vac2", pages: copy))
        }
        self.steps = steps
    }
}
