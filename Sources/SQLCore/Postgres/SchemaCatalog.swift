import Foundation

/// What the Schema view shows, read from the catalog: the store's tables (public) or a chapter's own.
public enum SchemaCatalog {
    public struct Table: Sendable, Hashable, Identifiable {
        public let name: String
        public let columns: [String]
        public let rows: Int
        public let bytes: Int64
        public var id: String { name }
    }

    public struct Column: Sendable, Hashable {
        public let name: String
        public let type: String
        public let notNull: Bool
        public let defaultValue: String?
        /// "PK", "UNIQUE", "FK → produtos"; empty for a column with no key.
        public let key: String
    }

    public struct Index: Sendable, Hashable {
        public let name: String
        public let definition: String
        public let bytes: Int64
    }

    public struct Constraint: Sendable, Hashable {
        public let name: String
        public let kind: String
        public let definition: String
        /// Filled in for FKs of other tables that point to this one.
        public let from: String?
    }

    public struct Detail: Sendable {
        public let columns: [Column]
        public let indexes: [Index]
        public let constraints: [Constraint]
        public let referencedBy: [Constraint]
    }

    /// The schema's tables in alphabetical order. A partitioned one adds up its partitions, which
    /// aren't listed separately.
    public static func tables(_ c: PGConnection, schema: String) throws -> [Table] {
        let found = try c.execNow("""
            SELECT c.relname, quote_ident(c.relname), quote_literal(c.relname),
                   (SELECT string_agg(quote_ident(a.attname), ',' ORDER BY a.attnum) FROM pg_attribute a
                    WHERE a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped),
                   coalesce((SELECT sum(pg_total_relation_size(t.relid)) FROM pg_partition_tree(c.oid) t), pg_total_relation_size(c.oid))
            FROM pg_class c
            WHERE c.relnamespace = '\(schema)'::regnamespace AND c.relkind IN ('r', 'p') AND NOT c.relispartition
            ORDER BY c.relname
            """).result.rows
        guard !found.isEmpty else { return [] }
        let counts = try c.execNow(found.map { "SELECT \($0[2]!), count(*) FROM \(schema).\($0[1]!)" }.joined(separator: "\nUNION ALL\n")).result.rows
        let rows = Dictionary(uniqueKeysWithValues: counts.map { ($0[0] ?? "", $0[1].flatMap { Int($0) } ?? 0) })
        return found.map { row in
            let name = row[0] ?? ""
            return Table(name: name, columns: (row[3] ?? "").split(separator: ",").map(String.init), rows: rows[name] ?? 0,
                         bytes: row[4].flatMap { Int64($0) } ?? 0)
        }
    }

    /// The schema's tables with their columns and foreign keys, for the diagram. A table from
    /// another schema that one of them references comes in by name only.
    public static func diagram(_ c: PGConnection, schema: String) throws -> SchemaDiagram {
        let counts = Dictionary(uniqueKeysWithValues: try tables(c, schema: schema).map { ($0.name, $0.rows) })
        let columns = try c.execNow("""
            SELECT c.relname, a.attname, format_type(a.atttypid, a.atttypmod),
                   EXISTS (SELECT FROM pg_constraint k WHERE k.conrelid = c.oid AND k.contype = 'p' AND a.attnum = ANY (k.conkey)),
                   EXISTS (SELECT FROM pg_constraint k WHERE k.conrelid = c.oid AND k.contype = 'f' AND a.attnum = ANY (k.conkey))
            FROM pg_class c JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
            WHERE c.relnamespace = '\(schema)'::regnamespace AND c.relkind IN ('r', 'p') AND NOT c.relispartition
            ORDER BY c.relname, a.attnum
            """).result.rows
        let links = try c.execNow("""
            SELECT c.relname, a.attname, r.relname, r.relnamespace::regnamespace::text, ra.attname
            FROM pg_constraint k
            JOIN pg_class c ON c.oid = k.conrelid AND NOT c.relispartition
            JOIN pg_class r ON r.oid = k.confrelid
            JOIN pg_attribute a ON a.attrelid = k.conrelid AND a.attnum = k.conkey[1]
            JOIN pg_attribute ra ON ra.attrelid = k.confrelid AND ra.attnum = k.confkey[1]
            WHERE k.contype = 'f' AND k.conparentid = 0 AND c.relnamespace = '\(schema)'::regnamespace
            ORDER BY 1, a.attnum, 3
            """).result.rows
        var tables: [SchemaDiagram.Table] = []
        for row in columns {
            let name = row[0] ?? ""
            if tables.last?.name != name { tables.append(.init(name: name, rows: counts[name])) }
            tables[tables.count - 1].columns.append(.init(
                name: row[1] ?? "", type: SchemaDiagram.shortType(row[2] ?? ""), isPrimary: row[3] == "t", isForeign: row[4] == "t"))
        }
        var found: [SchemaDiagram.Link] = []
        for row in links {
            let home = row[3] ?? "", target = (home == schema ? "" : home + ".") + (row[2] ?? "")
            if home != schema, !tables.contains(where: { $0.name == target }) { tables.append(.init(name: target, rows: nil)) }
            found.append(.init(from: row[0] ?? "", column: row[1] ?? "", to: target, toColumn: row[4] ?? ""))
        }
        return SchemaDiagram(tables: tables, links: found)
    }

    public static func detail(_ c: PGConnection, schema: String, table: String) throws -> Detail {
        // With the schema in search_path, the definitions come out without its prefix.
        try c.execNow("SET search_path TO \(schema), public")
        let oid = "(SELECT oid FROM pg_class WHERE relnamespace = '\(schema)'::regnamespace AND relname = \(literal(table)))"
        let columns = try c.execNow("""
            SELECT a.attname, format_type(a.atttypid, a.atttypmod), a.attnotnull, pg_get_expr(d.adbin, d.adrelid),
                   (SELECT string_agg(k.label, ', ' ORDER BY k.label = 'PK' DESC, k.label) FROM (
                        SELECT DISTINCT CASE contype WHEN 'p' THEN 'PK' WHEN 'u' THEN 'UNIQUE' ELSE 'FK → ' || confrelid::regclass END AS label
                        FROM pg_constraint
                        WHERE conrelid = a.attrelid AND a.attnum = ANY (conkey)
                          AND (contype IN ('p', 'f') OR contype = 'u' AND cardinality(conkey) = 1)) k)
            FROM pg_attribute a
            LEFT JOIN pg_attrdef d ON d.adrelid = a.attrelid AND d.adnum = a.attnum
            WHERE a.attrelid = \(oid) AND a.attnum > 0 AND NOT a.attisdropped
            ORDER BY a.attnum
            """).result.rows.map {
            Column(name: $0[0] ?? "", type: $0[1] ?? "", notNull: $0[2] == "t", defaultValue: $0[3], key: $0[4] ?? "")
        }
        let indexes = try c.execNow("""
            SELECT i.relname, pg_get_indexdef(i.oid), coalesce((SELECT sum(pg_relation_size(t.relid)) FROM pg_partition_tree(i.oid) t), pg_relation_size(i.oid))
            FROM pg_index x JOIN pg_class i ON i.oid = x.indexrelid
            WHERE x.indrelid = \(oid)
            ORDER BY i.relname
            """).result.rows.map {
            Index(name: $0[0] ?? "", definition: $0[1] ?? "", bytes: $0[2].flatMap { Int64($0) } ?? 0)
        }
        // In PostgreSQL 18, NOT NULL constraints also become pg_constraint rows (contype 'n'): they
        // already show up in the column list.
        let constraints = try c.execNow("""
            SELECT conname, contype::text, pg_get_constraintdef(oid), NULL
            FROM pg_constraint
            WHERE conrelid = \(oid) AND contype <> 'n'
            ORDER BY array_position(ARRAY['p', 'u', 'f', 'c', 'x'], contype::text), conname
            """).result.rows
        let referencedBy = try c.execNow("""
            SELECT conname, contype::text, pg_get_constraintdef(oid), conrelid::regclass::text
            FROM pg_constraint
            WHERE confrelid = \(oid) AND contype = 'f' AND conrelid <> confrelid
            ORDER BY 4, 1
            """).result.rows
        let read = { (rows: [[String?]]) in
            rows.map { Constraint(name: $0[0] ?? "", kind: $0[1] ?? "", definition: $0[2] ?? "", from: $0[3]) }
        }
        return Detail(columns: columns, indexes: indexes, constraints: read(constraints), referencedBy: read(referencedBy))
    }

    public static func sample(_ c: PGConnection, schema: String, table: String) throws -> PGResult {
        try c.execNow("SELECT * FROM \(schema).\(identifier(table)) LIMIT 100").result
    }

    /// Outside the store the name carries the schema: in the editor, search_path is just public.
    public static func select(_ table: Table, in schema: String) -> String {
        "SELECT " + table.columns.joined(separator: ", ") + "\nFROM " + (schema == "public" ? "" : schema + ".") + identifier(table.name) + "\nLIMIT 100;"
    }

    /// The learner can create `"Minha Tabela"`: without the quotes the catalog shows it, and the
    /// SELECT can't find it.
    private static func identifier(_ name: String) -> String {
        name.range(of: "^[a-z_][a-z0-9_]*$", options: .regularExpression) != nil ? name : "\"" + name.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    private static func literal(_ text: String) -> String { "'" + text.replacingOccurrences(of: "'", with: "''") + "'" }
}
