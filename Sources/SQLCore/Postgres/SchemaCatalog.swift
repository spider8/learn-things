/// O que o Esquema mostra, lido do catálogo: as tabelas da loja (public) ou as próprias de um capítulo.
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
        /// "PK", "UNIQUE", "FK → produtos"; vazio na coluna sem chave.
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
        /// Preenchido nas FKs de outras tabelas que apontam para esta.
        public let from: String?
    }

    public struct Detail: Sendable {
        public let columns: [Column]
        public let indexes: [Index]
        public let constraints: [Constraint]
        public let referencedBy: [Constraint]
    }

    /// As tabelas do schema em ordem alfabética. Uma particionada soma as partições, que não
    /// aparecem à parte.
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

    public static func detail(_ c: PGConnection, schema: String, table: String) throws -> Detail {
        // Com o schema no search_path, as definições saem sem o prefixo dele.
        try c.execNow("SET search_path TO \(schema), public")
        let oid = "(SELECT oid FROM pg_class WHERE relnamespace = '\(schema)'::regnamespace AND relname = '\(table)')"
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
        // Em PostgreSQL 18 os NOT NULL também viram linhas de pg_constraint (contype 'n'):
        // eles já aparecem na lista de colunas.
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
        try c.execNow("SELECT * FROM \(schema).\(table) LIMIT 100").result
    }

    /// Fora da loja o nome leva o schema: no editor o search_path é só o public.
    public static func select(_ table: Table, in schema: String) -> String {
        "SELECT " + table.columns.joined(separator: ", ") + "\nFROM " + (schema == "public" ? "" : schema + ".") + table.name + "\nLIMIT 100;"
    }
}
