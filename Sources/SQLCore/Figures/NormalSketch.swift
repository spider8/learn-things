/// Cinco linhas do `planilhao` do capítulo 11 e os três cortes que as levam à 3FN.
package struct DecompositionSketch: Sendable {
    package struct Row: Sendable {
        package let order: Int, date: String, email: String, name: String, city: String
        package let sku: String, product: String, price: Int, quantity: Int, paid: Int
    }

    /// Os quatro assuntos misturados na linha, cada um com o seu determinante.
    package enum Fact: Int, CaseIterable, Sendable { case customer, order, item, product }

    package enum Stage: Int, CaseIterable, Sendable {
        /// O planilhão, a 2FN em dois cortes, a 3FN, e o join de volta.
        case wide, products, orders, customers, joined

        /// Que assuntos moram juntos.
        package var tables: [[Fact]] {
            switch self {
            case .wide, .joined: [[.customer, .order, .item, .product]]
            case .products: [[.customer, .order, .item], [.product]]
            case .orders: [[.customer, .order], [.item], [.product]]
            case .customers: [[.customer], [.order], [.item], [.product]]
            }
        }
    }

    package enum Mishap: String, CaseIterable, Sendable { case none, rename, insert, delete }
    /// O que uma escrita faz com um pedaço de linha.
    package enum Effect: Sendable { case none, changed, stale, removed, lost }

    package let stage: Stage

    package init(_ stage: Stage) { self.stage = stage }

    package func table(of fact: Fact) -> [Fact] { stage.tables.first { $0.contains(fact) }! }

    /// A chave da linha na tabela em que o assunto mora.
    private static func key(_ row: Row, _ table: [Fact]) -> String {
        if table.contains(.item) { return "\(row.order) \(row.sku)" }
        return table.contains(.order) ? "\(row.order)" : table.contains(.customer) ? row.email : row.sku
    }

    private func keys(_ table: [Fact]) -> [String] {
        Self.rows.reduce(into: []) { keys, row in
            let key = Self.key(row, table)
            if !keys.contains(key) { keys.append(key) }
        }
    }

    package func count(_ table: [Fact]) -> Int { keys(table).count }

    /// A linha da tabela em que o pedaço cai: pedaços iguais caem na mesma.
    package func slot(_ row: Int, _ fact: Fact) -> Int {
        let table = table(of: fact)
        return keys(table).firstIndex(of: Self.key(Self.rows[row], table))!
    }

    /// Se o mesmo fato já está gravado numa linha de cima da mesma tabela.
    package func isCopy(_ row: Int, _ fact: Fact) -> Bool {
        (0..<row).contains { Self.key(Self.rows[$0], [fact]) == Self.key(Self.rows[row], [fact]) && slot($0, fact) != slot(row, fact) }
    }

    /// `UPDATE … SET nome WHERE pedido_id = 1`, e `DELETE … WHERE pedido_id = 37`.
    package func effect(_ mishap: Mishap, row: Int, _ fact: Fact) -> Effect {
        let r = Self.rows[row], alone = table(of: fact) == [fact]
        // O join é uma consulta: a escrita é feita nas quatro tabelas, e ele mostra o que elas passaram a ter.
        if stage == .joined {
            return mishap == .rename && fact == .customer && r.email == Self.rows[0].email ? .changed : mishap == .delete && r.order == 37 ? .removed : .none
        }
        switch mishap {
        case .none, .insert: return .none
        case .rename:
            guard fact == .customer, r.email == Self.rows[0].email else { return .none }
            return alone || r.order == 1 ? .changed : .stale
        case .delete:
            guard r.order == 37 else { return .none }
            switch fact {
            case .order, .item: return .removed
            case .customer, .product:
                if alone { return .none }
                // O fato some do banco se nenhuma linha que fica o repete.
                return Self.rows.contains { $0.order != 37 && Self.key($0, [fact]) == Self.key(r, [fact]) } ? .removed : .lost
            }
        }
    }

    /// Um produto sem pedido só cabe onde o produto é a chave.
    package var acceptsLoneProduct: Bool { stage == .joined || table(of: .product) == [.product] }

    package static let rows = [
        Row(order: 1, date: "2025-02-07", email: "henrique.alves@email.com", name: "Henrique Alves", city: "Recife", sku: "SKU-012", product: "Fone Bluetooth", price: 69_900, quantity: 1, paid: 68_502),
        Row(order: 1, date: "2025-02-07", email: "henrique.alves@email.com", name: "Henrique Alves", city: "Recife", sku: "SKU-019", product: "Cadeira ergonômica", price: 189_900, quantity: 1, paid: 182_304),
        Row(order: 37, date: "2025-10-05", email: "karina.ribeiro@email.com", name: "Karina Ribeiro", city: "Campinas", sku: "SKU-017", product: "Jogo de panelas", price: 74_900, quantity: 1, paid: 71_904),
        Row(order: 37, date: "2025-10-05", email: "karina.ribeiro@email.com", name: "Karina Ribeiro", city: "Campinas", sku: "SKU-025", product: "SQL Performance Explained", price: 19_900, quantity: 2, paid: 18_706),
        Row(order: 40, date: "2025-01-25", email: "henrique.alves@email.com", name: "Henrique Alves", city: "Recife", sku: "SKU-017", product: "Jogo de panelas", price: 74_900, quantity: 1, paid: 74_900),
    ]
}

/// Pedidos e clientes separados por uma coluna, e o join das duas partes.
package struct SplitSketch: Sendable {
    package enum Cut: String, CaseIterable, Sendable { case city = "cliente_cidade", email = "cliente_email" }
    package struct Row: Hashable, Sendable { package let order: Int, customer: String, city: String?, email: String }
    package struct Part: Hashable, Sendable { package let key: String?, name: String }
    package struct Joined: Hashable, Sendable { package let order: Int, key: String, customer: String, real: Bool }

    package let cut: Cut

    package init(_ cut: Cut) { self.cut = cut }

    private func key(_ row: Row) -> String? { cut == .city ? row.city : row.email }

    package var orders: [Part] { Self.rows.map { Part(key: key($0), name: "\($0.order)") } }
    package var customers: [Part] {
        Self.rows.reduce(into: []) { parts, row in
            let part = Part(key: key(row), name: row.customer)
            if !parts.contains(part) { parts.append(part) }
        }
    }

    /// Uma linha para cada par com a mesma chave. NULL não é igual a NULL.
    package var joined: [Joined] {
        Self.rows.flatMap { row in
            customers.compactMap { other in
                guard let mine = key(row), mine == other.key else { return nil }
                return Joined(order: row.order, key: mine, customer: other.name, real: row.customer == other.name)
            }
        }
    }

    package var lost: [Row] { Self.rows.filter { row in !joined.contains { $0.order == row.order } } }

    package static let rows = [
        Row(order: 4, customer: "Bruno", city: "Rio de Janeiro", email: "bruno.lima@…"), Row(order: 5, customer: "Lucas", city: "Rio de Janeiro", email: "lucas.carvalho@…"),
        Row(order: 17, customer: "Úrsula", city: nil, email: "ursula.pinto@…"), Row(order: 23, customer: "Lucas", city: "Rio de Janeiro", email: "lucas.carvalho@…"),
    ]
    /// Os 60 pedidos do capítulo: o que cada corte reconstrói (c11-x23 e c11-x24).
    package static let whole: [Cut: (original: Int, rebuilt: Int, spurious: Int, lost: Int)] = [.city: (60, 115, 60, 5), .email: (60, 60, 0, 0)]
}

/// O fecho de um conjunto de atributos: aplicar dependências até nada mudar.
package struct ClosureSketch: Sendable {
    package struct Dependency: Identifiable, Sendable {
        package let id: Int, left: [String], right: [String]
    }
    package enum Kind: Sendable { case key, whole, part, through }

    package let start: Set<String>

    package init(start: Set<String>) { self.start = start }

    /// O conjunto depois de cada dependência aplicada, com a que o ampliou.
    package var steps: [(applied: Dependency?, set: Set<String>)] {
        var set = start, steps: [(applied: Dependency?, set: Set<String>)] = [(nil, set)]
        while let next = Self.dependencies.first(where: { set.isSuperset(of: $0.left) && !set.isSuperset(of: $0.right) }) {
            set.formUnion(next.right)
            steps.append((next, set))
        }
        return steps
    }

    package var closure: Set<String> { steps.last!.set }
    package var isSuperkey: Bool { closure.count == Self.attributes.count }

    /// De que o atributo depende: a chave toda, parte dela, ou outro atributo no meio.
    package static func kind(of attribute: String) -> Kind {
        if key.contains(attribute) { return .key }
        let from = dependencies.first { $0.right.contains(attribute) }!.left
        return Set(from) == Set(key) ? .whole : from.allSatisfy(key.contains) ? .part : .through
    }

    package static let key = ["pedido_id", "sku"]
    package static let dependencies = [
        Dependency(id: 0, left: ["pedido_id"], right: ["data_pedido", "cliente_email"]),
        Dependency(id: 1, left: ["cliente_email"], right: ["cliente_nome", "cliente_cidade", "cliente_uf"]),
        Dependency(id: 2, left: ["sku"], right: ["produto_nome", "categoria", "preco_tabela"]),
        Dependency(id: 3, left: ["pedido_id", "sku"], right: ["quantidade", "preco_unitario"]),
    ]
    package static let attributes = [
        "pedido_id", "data_pedido", "cliente_email", "cliente_nome", "cliente_cidade", "cliente_uf",
        "sku", "produto_nome", "categoria", "preco_tabela", "quantidade", "preco_unitario",
    ]
}

/// Os três esquemas do suporte e as duas escritas que cada regra proíbe.
package struct SupportSketch: Sendable {
    package enum Schema: String, CaseIterable, Sendable { case third, boyceCodd, composite }
    package enum Rule: Sendable { case oneAnalystPerArea, oneAreaPerAnalyst }
    package enum Write: String, CaseIterable, Sendable {
        case luana, bianca
        package var row: [String] { self == .luana ? ["Elisa", "hardware", "Luana"] : ["Ana", "hardware", "Bianca"] }
        package var breaks: Rule { self == .luana ? .oneAreaPerAnalyst : .oneAnalystPerArea }
    }
    package enum Outcome: Equatable, Sendable { case accepted, nowhere, rejected(String) }

    package static func rules(_ schema: Schema) -> [Rule] {
        switch schema {
        case .third: [.oneAnalystPerArea]
        case .boyceCodd: [.oneAreaPerAnalyst]
        case .composite: [.oneAnalystPerArea, .oneAreaPerAnalyst]
        }
    }

    package static func outcome(_ write: Write, in schema: Schema) -> Outcome {
        guard rules(schema).contains(write.breaks) else { return .accepted }
        if write.breaks == .oneAnalystPerArea { return .rejected("23505") }
        return schema == .boyceCodd ? .nowhere : .rejected("23503")
    }
}
