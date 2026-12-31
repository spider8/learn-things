/// Um join como a grade de todos os pares: o `ON` apaga células, e cada tipo de join lê a grade de um jeito.
package struct JoinGridSketch: Sendable {
    package enum Kind: String, CaseIterable, Sendable {
        case cross = "CROSS JOIN", inner = "INNER JOIN", left = "LEFT JOIN", right = "RIGHT JOIN", full = "FULL JOIN", exists = "EXISTS", notExists = "NOT EXISTS"

        package var isJoin: Bool { self != .exists && self != .notExists }
        package var keepsLeft: Bool { self == .left || self == .full }
        package var keepsRight: Bool { self == .right || self == .full }
    }

    package struct Row: Hashable, Sendable {
        /// O nome do cliente e o número do pedido; nulo é o lado que ficou sem par.
        package let customer: String?
        package let order: Int?
    }

    package static let customers = [(id: 1, name: "Ana"), (id: 2, name: "Bruno"), (id: 23, name: "Wanda")]
    /// O pedido 4 aponta para um cliente que não existe: só possível sem a chave estrangeira.
    package static let orders = [(id: 1, customer: 1), (id: 2, customer: 1), (id: 3, customer: 2), (id: 4, customer: 99)]

    package let kind: Kind
    /// O `ON` pede também `c.name = 'Ana'`.
    package let onlyAna: Bool

    package init(_ kind: Kind, onlyAna: Bool = false) {
        self.kind = kind
        self.onlyAna = onlyAna
    }

    package func matches(_ row: Int, _ column: Int) -> Bool {
        kind == .cross || Self.orders[column].customer == Self.customers[row].id && (!onlyAna || Self.customers[row].name == "Ana")
    }
    package func rowIsEmpty(_ row: Int) -> Bool { !Self.orders.indices.contains { matches(row, $0) } }
    package func columnIsEmpty(_ column: Int) -> Bool { !Self.customers.indices.contains { matches($0, column) } }

    package var result: [Row] {
        let rows = Self.customers.indices, columns = Self.orders.indices
        switch kind {
        case .exists: return rows.filter { !rowIsEmpty($0) }.map { Row(customer: Self.customers[$0].name, order: nil) }
        case .notExists: return rows.filter(rowIsEmpty).map { Row(customer: Self.customers[$0].name, order: nil) }
        default:
            let pairs = rows.flatMap { row in columns.filter { matches(row, $0) }.map { Row(customer: Self.customers[row].name, order: Self.orders[$0].id) } }
            return pairs + (kind.keepsLeft ? rows.filter(rowIsEmpty).map { Row(customer: Self.customers[$0].name, order: nil) } : [])
                + (kind.keepsRight ? columns.filter(columnIsEmpty).map { Row(customer: nil, order: Self.orders[$0].id) } : [])
        }
    }

    /// A consulta, com as duas tabelas da figura nos nomes do capítulo.
    package var sql: String {
        let on = "p.customer_id = c.id" + (onlyAna ? " AND c.name = 'Ana'" : "")
        switch kind {
        case .cross: return "SELECT c.name, p.id\nFROM customers c\nCROSS JOIN orders p"
        case .exists, .notExists: return "SELECT c.name\nFROM customers c\nWHERE \(kind.rawValue) (SELECT 1 FROM orders p WHERE \(on))"
        default: return "SELECT c.name, p.id\nFROM customers c\n\(kind.rawValue) orders p ON \(on)"
        }
    }
}

/// Os três algoritmos de join sobre os mesmos dados de brinquedo, um movimento por passo.
package struct JoinAlgorithmSketch: Sendable {
    package enum Method: String, CaseIterable, Sendable { case nestedLoop, indexed, hash, merge }

    package enum Move: Hashable, Sendable {
        /// Nested Loop: uma linha de fora, e o lado de dentro inteiro ou só o trecho do índice.
        case loop(Int)
        case build
        /// Hash Join: o evento desta posição do arquivo sonda a tabela.
        case probe(Int)
        /// Hash Join em lotes: as contas e depois os eventos são separados, e cada lote volta do disco.
        case splitAccounts, splitEvents, batch(Int)
        case sort
        /// Merge Join: a conta avança, e os eventos dela.
        case advance(Int)
    }

    /// O `account_id` de cada evento, na ordem do arquivo.
    package static let file = [3, 1, 5, 3, 2, 1, 3, 5]
    package static let buckets = 4

    package let method: Method
    /// As contas de fora são de 1 até aqui.
    package let accounts: Int
    /// A condição é `e.account_id < c.id`, e não a igualdade.
    package let less: Bool
    /// A memória só comporta duas contas.
    package let tight: Bool

    package init(_ method: Method, accounts: Int = 5, less: Bool = false, tight: Bool = false) {
        self.method = method
        self.accounts = accounts
        self.less = less
        self.tight = tight
    }

    package var available: Bool { !less || method == .nestedLoop || method == .indexed }

    /// Em quantos lotes a tabela hash se parte: sempre uma potência de dois.
    package var batches: Int {
        guard method == .hash, tight else { return 1 }
        var n = 1
        while n * 2 < accounts { n *= 2 }
        return n
    }
    package var places: Int { batches > 1 ? batches : Self.buckets }
    /// O balde (ou o lote) de uma conta. A função de hash da figura é o resto da divisão.
    package func place(of account: Int) -> Int { account % places }

    /// As posições do arquivo na ordem da chave: as entradas do índice, ou o resultado do `Sort`.
    package static let ordered = file.indices.sorted { (file[$0], $0) < (file[$1], $1) }

    package func matches(_ account: Int) -> [Int] {
        guard account <= accounts else { return [] }
        return Self.file.indices.filter { less ? Self.file[$0] < account : Self.file[$0] == account }
    }

    package var moves: [Move] {
        switch method {
        case .nestedLoop, .indexed: (1...accounts).map { .loop($0) }
        case .hash: batches > 1 ? [.splitAccounts, .splitEvents] + (1..<batches).map { .batch($0) } : [.build] + Self.file.indices.map { .probe($0) }
        case .merge: [.sort] + (1...accounts).map { .advance($0) }
        }
    }

    /// Os eventos cujos pares saem neste movimento.
    package func found(_ move: Move) -> [Int] {
        switch move {
        case .loop(let account), .advance(let account): matches(account)
        case .probe(let position): Self.file[position] <= accounts ? [position] : []
        case .splitEvents: Self.file.indices.filter { place(of: Self.file[$0]) == 0 && Self.file[$0] <= accounts }
        case .batch(let batch): Self.file.indices.filter { place(of: Self.file[$0]) == batch && Self.file[$0] <= accounts }
        case .build, .splitAccounts, .sort: []
        }
    }

    /// Quantas linhas de `events` este movimento lê, do arquivo ou de um arquivo temporário.
    package func reads(_ move: Move) -> Int {
        switch move {
        case .loop(let account): method == .nestedLoop ? Self.file.count : matches(account).count
        case .probe: 1
        case .splitEvents, .sort: Self.file.count
        case .batch(let batch): Self.file.filter { place(of: $0) == batch }.count
        case .build, .splitAccounts, .advance: 0
        }
    }

    package func pairs(through step: Int) -> Int { moves.prefix(step + 1).reduce(0) { $0 + found($1).count } }
    package func reads(through step: Int) -> Int { moves.prefix(step + 1).reduce(0) { $0 + reads($1) } }
    package var totalReads: Int { reads(through: moves.count) }
}

/// Uma subconsulta `LATERAL` com `LIMIT 2`, refeita para cada cliente.
package struct LateralSketch: Sendable {
    package struct Order: Identifiable, Hashable, Sendable {
        package let id: Int
        package let day: String
    }

    package static let customers = [
        (id: 22, name: "Vitor", orders: [Order(id: 177, day: "2025-12-28"), .init(id: 216, day: "2025-12-15"), .init(id: 234, day: "2025-10-14")]),
        (id: 23, name: "Wanda", orders: []),
        (id: 24, name: "Xavier", orders: [Order(id: 28, day: "2025-11-05"), .init(id: 67, day: "2025-10-23"), .init(id: 106, day: "2025-10-10")]),
    ]

    package struct Row: Identifiable, Hashable, Sendable {
        package let customer: String
        package let order: Order?
        package var id: String { "\(customer) \(order?.id ?? 0)" }
    }

    package let keepsEmpty: Bool

    package init(keepsEmpty: Bool) { self.keepsEmpty = keepsEmpty }

    /// As linhas que um cliente manda para o resultado.
    package func rows(_ index: Int) -> [Row] {
        let customer = Self.customers[index]
        let rows = customer.orders.prefix(2).map { Row(customer: customer.name, order: $0) }
        return rows.isEmpty && keepsEmpty ? [Row(customer: customer.name, order: nil)] : rows
    }
    package var result: [Row] { Self.customers.indices.flatMap(rows) }

    package func sql(id: String = "c.id") -> [String] {
        ["SELECT c.name, u.id, u.day", "FROM customers c", (keepsEmpty ? "LEFT" : "CROSS") + " JOIN LATERAL (", "  SELECT p.id, p.created_at::date AS day", "  FROM orders p", "  WHERE p.customer_id = \(id)",
         "  ORDER BY p.created_at DESC, p.id DESC", "  LIMIT 2", ") u" + (keepsEmpty ? " ON true" : ""), "WHERE c.id BETWEEN 22 AND 24"]
    }
}
