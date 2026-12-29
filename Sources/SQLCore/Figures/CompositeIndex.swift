/// Dois índices com as mesmas colunas em ordens diferentes, e o trecho de cada um que uma consulta lê (capítulo 14).
/// As posições saem de `EventosTable`; as páginas e as descidas foram medidas, e `AccessFigureTests` mede de novo.
public struct CompositeIndex: Sendable {
    public struct Reading: Sendable {
        public let columns: [String]
        /// Os grupos da primeira coluna, na ordem do índice, com o nome do que cada um é.
        public let groups: [(name: String, range: Range<Int>)]
        /// As entradas lidas, e entre elas as que servem.
        public let read: [Range<Int>]
        public let hits: [Range<Int>]
        /// Onde cada descida pousou, na ordem.
        public let landings: [Int]
        public let searches: Int
        public let pages: Int

        public var entries: Int { read.reduce(0) { $0 + $1.count } }
        public var kept: Int { hits.reduce(0) { $0 + $1.count } }
    }

    public enum Query: String, CaseIterable, Sendable {
        case both, interval, kind, user, error

        public var condition: String {
            switch self {
            case .both: "tipo = 'compra' AND criado_em >= '2025-06-01' AND criado_em < '2025-06-15'"
            case .interval: "criado_em >= '2025-06-01' AND criado_em < '2025-06-15'"
            case .kind: "tipo = 'compra'"
            case .user: "usuario_id = 4242"
            case .error: "tipo = 'erro'"
            }
        }
        /// A outra coluna, além de `tipo`.
        public var partner: String { self == .user || self == .error ? "usuario_id" : "criado_em" }
    }

    public let query: Query
    /// O índice que começa por `tipo` e o que começa pela outra coluna.
    public let readings: [Reading]

    private typealias Table = EventosTable
    /// As linhas da quinzena, que na tabela são seguidas.
    static let fortnight = 108_720...118_799
    static let chosenUser = 4242

    /// Os tipos em ordem alfabética, com as linhas de cada um na ordem do segundo campo.
    private static let kinds: [(name: String, ids: [Int], users: [Int])] = Table.Kind.allCases.sorted { $0.rawValue < $1.rawValue }.map { kind in
        let ids = (1...Table.rows).filter { Table.kind($0) == kind }
        return (kind.rawValue, ids, ids.map(Table.user).sorted())
    }

    public init(_ query: Query) {
        self.query = query
        var groups: [(name: String, range: Range<Int>)] = [], start = 0
        for kind in Self.kinds {
            groups.append((kind.name, start..<start + kind.ids.count))
            start += kind.ids.count
        }

        // Pelo tipo: em cada grupo visitado, um trecho contínuo.
        var spans: [Range<Int>] = []
        for (kind, group) in zip(Self.kinds, groups) {
            let first: Int, count: Int
            switch query {
            case .both, .interval:
                if query == .both, kind.name != "compra" { continue }
                first = kind.ids.firstIndex { Self.fortnight.contains($0) } ?? 0
                count = kind.ids.count { Self.fortnight.contains($0) }
            case .kind, .error:
                guard kind.name == (query == .kind ? "compra" : "erro") else { continue }
                (first, count) = (0, kind.ids.count)
            case .user:
                first = kind.users.firstIndex { $0 >= Self.chosenUser } ?? kind.users.count
                count = kind.users.count { $0 == Self.chosenUser }
            }
            spans.append(group.range.lowerBound + first..<group.range.lowerBound + first + count)
        }
        let jumps = query == .interval || query == .user
        let byKind = Reading(columns: ["tipo", query.partner], groups: groups, read: spans.filter { !$0.isEmpty }, hits: spans.filter { !$0.isEmpty },
                             landings: jumps ? zip(groups, spans).flatMap { [$0.range.lowerBound, $1.lowerBound] } : [spans[0].lowerBound],
                             searches: [.interval: 9, .user: 8][query] ?? 1, pages: [.both: 4, .interval: 70, .kind: 38, .user: 25, .error: 4][query]!)

        // Pela outra coluna: um trecho só, com as que servem espalhadas nele.
        let whole = 0..<Table.rows
        let read: Range<Int>, hits: [Range<Int>]
        switch query {
        case .interval, .both:
            read = Self.fortnight.lowerBound - 1..<Self.fortnight.upperBound
            hits = query == .interval ? [read] : Self.runs(read) { Table.kind($0 + 1) == .compra }
        case .kind:
            read = whole
            hits = Self.runs(read) { Table.kind($0 + 1) == .compra }
        case .user:
            read = (Self.chosenUser - 1) * 10..<Self.chosenUser * 10
            hits = [read]
        case .error:
            read = whole
            // Dez linhas por usuário, e todas do mesmo tipo quando ele tem um erro.
            let order = Self.kindsByUser
            hits = Self.runs(read) { order[$0] == .erro }
        }
        let other = Reading(columns: [query.partner, "tipo"], groups: [(query.partner, whole)], read: [read], hits: hits, landings: [read.lowerBound], searches: 1,
                            pages: [.both: 51, .interval: 42, .kind: 769, .user: 2, .error: 254][query]!)
        readings = [byKind, other]
    }

    private static let kindsByUser: [Table.Kind] = {
        var of = [[Table.Kind]](repeating: [], count: Table.users + 1)
        for id in 1...Table.rows { of[Table.user(id)].append(Table.kind(id)) }
        return of.flatMap { $0.sorted { $0.rawValue < $1.rawValue } }
    }()

    private static func runs(_ range: Range<Int>, _ fits: (Int) -> Bool) -> [Range<Int>] {
        var runs: [Range<Int>] = [], start: Int?
        for i in range {
            if fits(i) { start = start ?? i } else if let from = start { runs.append(from..<i); start = nil }
        }
        if let start { runs.append(start..<range.upperBound) }
        return runs
    }
}
