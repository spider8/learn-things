/// Five rows of the chapter 11 `flat_sheet` and the three cuts that take them to 3NF.
package struct DecompositionSketch: Sendable {
    package struct Row: Sendable {
        package let order: Int, date: String, email: String, name: String, city: String
        package let sku: String, product: String, price: Int, quantity: Int, paid: Int
    }

    /// The four subjects mixed in the row, each with its determinant.
    package enum Fact: Int, CaseIterable, Sendable { case customer, order, item, product }

    package enum Stage: Int, CaseIterable, Sendable {
        /// The big flat sheet, 2NF in two cuts, 3NF, and the join back.
        case wide, products, orders, customers, joined

        /// Which subjects live together.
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
    /// What a write does to a piece of a row.
    package enum Effect: Sendable { case none, changed, stale, removed, lost }

    package let stage: Stage

    package init(_ stage: Stage) { self.stage = stage }

    package func table(of fact: Fact) -> [Fact] { stage.tables.first { $0.contains(fact) }! }

    /// The row's key in the table where the subject lives.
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

    /// The table row the piece lands on: equal pieces land on the same one.
    package func slot(_ row: Int, _ fact: Fact) -> Int {
        let table = table(of: fact)
        return keys(table).firstIndex(of: Self.key(Self.rows[row], table))!
    }

    /// Whether the same fact is already stored in a row above in the same table.
    package func isCopy(_ row: Int, _ fact: Fact) -> Bool {
        (0..<row).contains { Self.key(Self.rows[$0], [fact]) == Self.key(Self.rows[row], [fact]) && slot($0, fact) != slot(row, fact) }
    }

    /// `UPDATE … SET name WHERE order_id = 1`, and `DELETE … WHERE order_id = 37`.
    package func effect(_ mishap: Mishap, row: Int, _ fact: Fact) -> Effect {
        let r = Self.rows[row], alone = table(of: fact) == [fact]
        // The join is a query: the write is made to the four tables, and it shows what they now hold.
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
                // The fact disappears from the database if no remaining row repeats it.
                return Self.rows.contains { $0.order != 37 && Self.key($0, [fact]) == Self.key(r, [fact]) } ? .removed : .lost
            }
        }
    }

    /// A product without an order only fits where the product is the key.
    package var acceptsLoneProduct: Bool { stage == .joined || table(of: .product) == [.product] }

    package static let rows = [
        Row(order: 1, date: "2025-02-07", email: "henrique.alves@email.com", name: "Henrique Alves", city: "Recife", sku: "SKU-012", product: "Fone Bluetooth", price: 69_900, quantity: 1, paid: 68_502),
        Row(order: 1, date: "2025-02-07", email: "henrique.alves@email.com", name: "Henrique Alves", city: "Recife", sku: "SKU-019", product: "Cadeira ergonômica", price: 189_900, quantity: 1, paid: 182_304),
        Row(order: 37, date: "2025-10-05", email: "karina.ribeiro@email.com", name: "Karina Ribeiro", city: "Campinas", sku: "SKU-017", product: "Jogo de panelas", price: 74_900, quantity: 1, paid: 71_904),
        Row(order: 37, date: "2025-10-05", email: "karina.ribeiro@email.com", name: "Karina Ribeiro", city: "Campinas", sku: "SKU-025", product: "SQL Performance Explained", price: 19_900, quantity: 2, paid: 18_706),
        Row(order: 40, date: "2025-01-25", email: "henrique.alves@email.com", name: "Henrique Alves", city: "Recife", sku: "SKU-017", product: "Jogo de panelas", price: 74_900, quantity: 1, paid: 74_900),
    ]
}

/// Orders and customers separated by a column, and the join of the two parts.
package struct SplitSketch: Sendable {
    package enum Cut: String, CaseIterable, Sendable { case city = "customer_city", email = "customer_email" }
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

    /// One row for each pair with the same key. NULL is not equal to NULL.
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
    /// The chapter's 60 orders: what each cut reconstructs (c11-x23 and c11-x24).
    package static let whole: [Cut: (original: Int, rebuilt: Int, spurious: Int, lost: Int)] = [.city: (60, 115, 60, 5), .email: (60, 60, 0, 0)]
}

/// The closure of a set of attributes: apply dependencies until nothing changes.
package struct ClosureSketch: Sendable {
    package struct Dependency: Identifiable, Sendable {
        package let id: Int, left: [String], right: [String]
    }
    package enum Kind: Sendable { case key, whole, part, through }

    package let start: Set<String>

    package init(start: Set<String>) { self.start = start }

    /// The set after each applied dependency, with the one that expanded it.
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

    /// What the attribute depends on: the whole key, part of it, or another attribute in between.
    package static func kind(of attribute: String) -> Kind {
        if key.contains(attribute) { return .key }
        let from = dependencies.first { $0.right.contains(attribute) }!.left
        return Set(from) == Set(key) ? .whole : from.allSatisfy(key.contains) ? .part : .through
    }

    package static let key = ["order_id", "sku"]
    package static let dependencies = [
        Dependency(id: 0, left: ["order_id"], right: ["order_date", "customer_email"]),
        Dependency(id: 1, left: ["customer_email"], right: ["customer_name", "customer_city", "customer_state"]),
        Dependency(id: 2, left: ["sku"], right: ["product_name", "category", "list_price"]),
        Dependency(id: 3, left: ["order_id", "sku"], right: ["quantity", "unit_price"]),
    ]
    package static let attributes = [
        "order_id", "order_date", "customer_email", "customer_name", "customer_city", "customer_state",
        "sku", "product_name", "category", "list_price", "quantity", "unit_price",
    ]
}

/// The three support schemas and the two writes each rule forbids.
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
