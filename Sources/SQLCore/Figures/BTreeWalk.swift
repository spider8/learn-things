/// Uma busca na chave primária de `eventos`, página a página, do jeito que o `CREATE INDEX` a deixou: 547 folhas de 366
/// chaves, duas páginas internas e uma raiz. `BTreeWalkTests` compara a árvore com o `pageinspect` e as contagens
/// com os `Buffers` do servidor.
public struct BTreeWalk: Sendable {
    public enum Query: Hashable, Sendable {
        case one(Int)
        case range(Int, Int)
        case list([Int])

        public var condition: String {
            switch self {
            case .one(let id): "id = \(id)"
            case .range(let a, let b): "id BETWEEN \(a) AND \(b)"
            case .list(let ids): "id IN (\(ids.map(String.init).joined(separator: ", ")))"
            }
        }

        var ids: [ClosedRange<Int>] {
            switch self {
            case .one(let id): [id...id]
            case .range(let a, let b): [a...b]
            case .list(let ids): ids.sorted().map { $0...$0 }
            }
        }
    }

    public enum Level: Int, Sendable { case root, inner, leaf, table }

    public struct Step: Sendable {
        /// O nível lido neste passo; nulo antes de começar.
        public var level: Level?
        /// A primeira chave da descida em andamento.
        public var key: Int
        /// A página interna (0 ou 1) e a folha (0 a 546) do caminho.
        public var inner: Int
        public var leaf: Int
        /// As chaves aproveitadas na folha (nenhuma, se o id não existe), e as páginas da tabela lidas até aqui, na ordem.
        public var matches: ClosedRange<Int>?
        public var heap: [Int] = []
        public var descents = 0
        public var indexPages = 0
        /// Esta folha veio pelo encadeamento, e não por uma descida.
        public var followed = false
        public var pages: Int { indexPages + heap.count }
    }

    public static let keysPerLeaf = 366
    public static let leaves = (EventosTable.rows + keysPerLeaf - 1) / keysPerLeaf
    /// As páginas do arquivo onde moram a raiz e as duas internas, e quantas folhas a primeira interna aponta.
    public static let root = 290
    public static let inners = [3, 289]
    public static let firstInnerLeaves = 284

    /// A folha onde o id está ou, se não existe, onde estaria: a primeira ou a última.
    public static func leaf(of id: Int) -> Int { (min(max(id, 1), EventosTable.rows) - 1) / keysPerLeaf }
    public static func inner(of leaf: Int) -> Int { leaf < firstInnerLeaves ? 0 : 1 }
    /// A menor chave de uma folha: é ela que o pai guarda como separadora.
    public static func firstKey(_ leaf: Int) -> Int { leaf * keysPerLeaf + 1 }
    public static func keys(_ leaf: Int) -> ClosedRange<Int> { firstKey(leaf)...min(firstKey(leaf + 1) - 1, EventosTable.rows) }
    /// O número da página no arquivo: o `CREATE INDEX` gravou as internas e a raiz no meio das folhas.
    public static func block(_ leaf: Int) -> Int {
        let straight = leaf + 1
        return straight < inners[0] ? straight : straight + 1 < inners[1] ? straight + 1 : straight + 3
    }

    public let query: Query
    public let steps: [Step]

    public init(_ query: Query) {
        self.query = query
        let table = EventosTable.shared
        let wanted = query.ids
        func first(_ key: Int) -> Step { Step(key: key, inner: Self.inner(of: Self.leaf(of: key)), leaf: Self.leaf(of: key)) }
        var now = first(wanted[0].lowerBound), steps = [now], index = 0
        func enter(_ level: Level) {
            now.level = level
            if level == .root { now.descents += 1 }
            if level != .table { now.indexPages += 1 }
            steps.append(now)
        }
        while index < wanted.count {
            let start = wanted[index].lowerBound
            var fresh = first(start)
            (fresh.heap, fresh.descents, fresh.indexPages) = (now.heap, now.descents, now.indexPages)
            now = fresh
            enter(.root)
            enter(.inner)
            // As chaves seguintes da lista que moram na mesma folha saem na mesma descida.
            var last = index
            while last + 1 < wanted.count, Self.leaf(of: wanted[last + 1].lowerBound) == now.leaf { last += 1 }
            let end = wanted[last].upperBound
            guard (1...EventosTable.rows).contains(start) else {
                enter(.leaf)
                break
            }
            var from = start
            while true {
                now.matches = from...min(end, Self.keys(now.leaf).upperBound)
                enter(.leaf)
                let hits = last > index ? wanted[index...last].map(\.lowerBound) : Array(now.matches!)
                for page in hits.map(table.page) where !now.heap.contains(page) { now.heap.append(page) }
                enter(.table)
                guard Self.keys(now.leaf).upperBound < end else { break }
                from = Self.keys(now.leaf).upperBound + 1
                now.leaf += 1
                now.followed = true
            }
            index = last + 1
        }
        self.steps = steps
    }
}
