/// The catalog rows a `CREATE TABLE` writes, per feature turned on. Measured in `c33-x26`, turning
/// on one feature at a time.
package struct CatalogRows: Hashable, Sendable {
    package enum Feature: CaseIterable, Sendable {
        case table, primaryKey, identity, notNull, foreignKey, check, text

        /// In the order of `catalogs`: attribute, class, constraint, depend, index, sequence, trigger, type.
        fileprivate var rows: [Int] {
            switch self {
            case .table: [9, 1, 0, 3, 0, 0, 0, 2]
            case .primaryKey: [1, 1, 2, 3, 1, 0, 0, 0]
            case .identity: [9, 1, 1, 3, 0, 1, 0, 0]
            case .notNull: [0, 0, 1, 1, 0, 0, 0, 0]
            case .foreignKey: [0, 0, 1, 7, 0, 0, 4, 0]
            case .check: [0, 0, 1, 2, 0, 0, 0, 0]
            case .text: [12, 2, 0, 3, 1, 0, 0, 0]
            }
        }
    }

    package static let catalogs = ["pg_attribute", "pg_class", "pg_constraint", "pg_depend", "pg_index", "pg_sequence", "pg_trigger", "pg_type"]

    /// The features besides the table, which is always there.
    package var on: Set<Feature>

    package init(_ on: Set<Feature>) { self.on = on }

    /// How many rows of each feature land in a catalog.
    package func rows(in catalog: Int) -> [(feature: Feature, count: Int)] {
        Feature.allCases.filter { $0 == .table || on.contains($0) }.compactMap { feature in
            // The primary key and the identity ask for the same NOT NULL, which is only written once.
            let shared = feature == .identity && on.contains(.primaryKey) && (catalog == 2 || catalog == 3) ? 1 : 0
            let count = feature.rows[catalog] - shared
            return count > 0 ? (feature, count) : nil
        }
    }

    package func count(in catalog: Int) -> Int { rows(in: catalog).reduce(0) { $0 + $1.count } }
    package var total: Int { Self.catalogs.indices.reduce(0) { $0 + count(in: $1) } }

    package var sql: String {
        var columns = [
            "id int" + (on.contains(.identity) ? " GENERATED ALWAYS AS IDENTITY" : "") + (on.contains(.primaryKey) ? " PRIMARY KEY" : ""),
            "customer_id int" + (on.contains(.notNull) ? " NOT NULL" : "") + (on.contains(.foreignKey) ? " REFERENCES c33.store_customer (id)" : ""),
            "value numeric(10,2)" + (on.contains(.check) ? " CHECK (value > 0)" : ""),
        ]
        if on.contains(.text) { columns.append("obs text") }
        return "CREATE TABLE c33.order_no (\(columns.joined(separator: ", ")))"
    }
}
