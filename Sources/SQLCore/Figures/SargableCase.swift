/// Uma condição que o índice atende, ou não, com os números do servidor: o que é calculado linha a linha, o que é lido e o
/// que serve. `SargableCaseTests` compara cada caso com o `EXPLAIN (ANALYZE)`.
public struct SargableCase: Identifiable, Sendable {
    /// Uma chave que a figura mostra. `value` é o que a condição calcula com ela, quando calcula.
    public struct Key: Hashable, Sendable {
        public let key: String
        public let value: String
        public let matches: Bool
        /// Há chaves entre a anterior e esta.
        public var gap = false
    }

    public let id: String
    public let schema: String
    /// O que precisa existir antes, além do `setup` do capítulo.
    public var before: String?
    public let select: String
    public let condition: String
    /// O que está guardado no índice.
    public let indexed: String
    public let usesIndex: Bool
    /// O trecho do índice que serve, em fração do comprimento dele.
    public let match: ClosedRange<Double>
    public let keys: [Key]
    public let computed: Int
    public let kept: Int
    public let pages: Int
    public let node: String
    /// As páginas da tabela, e as que têm linhas que servem.
    public let tablePages: Int
    public let hits: [Int]

    public var sql: String { "SELECT \(select)\nWHERE \(condition)" }

    private static let rows = 120_000.0

    private static func days(_ values: Bool) -> [Key] {
        [Key(key: "01/01 00:04", value: "2025-01-01", matches: false), Key(key: "09/03 23:58", value: "2025-03-09", matches: false, gap: true),
         Key(key: "10/03 00:02", value: "2025-03-10", matches: true), Key(key: "10/03 23:59", value: "2025-03-10", matches: true, gap: true),
         Key(key: "11/03 00:03", value: "2025-03-11", matches: false), Key(key: "30/12 21:20", value: "2025-12-30", matches: false, gap: true)]
    }

    private static let march = (22_424 / rows)...(22_754 / rows)
    private static let emails = (6_384 / rows)...(6_408 / rows)
    private static let emailPages = [1, 49, 97, 145, 193, 241, 289, 337, 385, 433, 481, 529, 577, 625, 673, 722, 770, 818, 866, 914, 962, 1010, 1058, 1106]

    /// As quatro formas do capítulo 13, sobre `access_log`.
    public static let filters: [SargableCase] = [
        SargableCase(id: "cast", schema: "c13", select: "count(*) FROM access_log", condition: "created_at::date = '2025-03-10'", indexed: "created_at", usesIndex: false, match: march,
                     keys: days(true), computed: 120_000, kept: 330, pages: 1_154, node: "Seq Scan", tablePages: 1_154, hits: [215, 216, 217, 218]),
        SargableCase(id: "range", schema: "c13", select: "count(*) FROM access_log", condition: "created_at >= '2025-03-10' AND created_at < '2025-03-11'", indexed: "created_at", usesIndex: true, match: march,
                     keys: days(false), computed: 0, kept: 330, pages: 8, node: "Index Only Scan", tablePages: 1_154, hits: [215, 216, 217, 218]),
        SargableCase(id: "lower", schema: "c13", select: "id FROM access_log", condition: "lower(email) = 'u123@exemplo.com'", indexed: "email", usesIndex: false, match: emails,
                     keys: [Key(key: "U0@Exemplo.com", value: "u0@…", matches: false), Key(key: "U1239@Exemplo.com", value: "u1239@…", matches: false, gap: true),
                            Key(key: "U123@Exemplo.com", value: "u123@…", matches: true), Key(key: "U1240@Exemplo.com", value: "u1240@…", matches: false),
                            Key(key: "U9@Exemplo.com", value: "u9@…", matches: false, gap: true)],
                     computed: 120_000, kept: 24, pages: 1_154, node: "Seq Scan", tablePages: 1_154, hits: emailPages),
        SargableCase(id: "expression", schema: "c13", before: "CREATE INDEX ON access_log (lower(email))", select: "id FROM access_log", condition: "lower(email) = 'u123@exemplo.com'", indexed: "lower(email)", usesIndex: true, match: emails,
                     keys: [Key(key: "u0@exemplo.com", value: "", matches: false), Key(key: "u1239@exemplo.com", value: "", matches: false, gap: true),
                            Key(key: "u123@exemplo.com", value: "", matches: true), Key(key: "u1240@exemplo.com", value: "", matches: false),
                            Key(key: "u9@exemplo.com", value: "", matches: false, gap: true)],
                     computed: 0, kept: 24, pages: 26, node: "Bitmap Heap Scan", tablePages: 1_154, hits: emailPages),
    ]

    /// As do capítulo 16, sobre `sales`: a conta e o tipo do parâmetro.
    public static let rewrites: [SargableCase] = [
        SargableCase(id: "arithmetic", schema: "c16", before: "CREATE INDEX ON sales (total)", select: "count(*) FROM sales", condition: "total * 1.1 > 549", indexed: "total", usesIndex: false, match: (117_384 / rows)...1,
                     keys: [Key(key: "10.00", value: "11.000", matches: false), Key(key: "499.09", value: "548.999", matches: false, gap: true),
                            Key(key: "499.10", value: "549.010", matches: true), Key(key: "509.99", value: "560.989", matches: true, gap: true)],
                     computed: 120_000, kept: 2_616, pages: 1_023, node: "Seq Scan", tablePages: 1_023, hits: []),
        SargableCase(id: "constant", schema: "c16", before: "CREATE INDEX ON sales (total)", select: "count(*) FROM sales", condition: "total > 549 / 1.1", indexed: "total", usesIndex: true, match: (117_384 / rows)...1,
                     keys: [Key(key: "10.00", value: "", matches: false), Key(key: "499.09", value: "", matches: false, gap: true),
                            Key(key: "499.10", value: "", matches: true), Key(key: "509.99", value: "", matches: true, gap: true)],
                     computed: 0, kept: 2_616, pages: 11, node: "Index Only Scan", tablePages: 1_023, hits: []),
        SargableCase(id: "numeric", schema: "c16", select: "* FROM sales", condition: "id = 1234.0", indexed: "id", usesIndex: false, match: (1_233 / rows)...(1_234 / rows),
                     keys: [Key(key: "1", value: "1::numeric", matches: false), Key(key: "1233", value: "1233::numeric", matches: false, gap: true),
                            Key(key: "1234", value: "1234::numeric", matches: true), Key(key: "1235", value: "1235::numeric", matches: false),
                            Key(key: "120000", value: "120000::numeric", matches: false, gap: true)],
                     computed: 120_000, kept: 1, pages: 1_023, node: "Seq Scan", tablePages: 1_023, hits: [10]),
        SargableCase(id: "integer", schema: "c16", select: "* FROM sales", condition: "id = 1234", indexed: "id", usesIndex: true, match: (1_233 / rows)...(1_234 / rows),
                     keys: [Key(key: "1", value: "", matches: false), Key(key: "1233", value: "", matches: false, gap: true),
                            Key(key: "1234", value: "", matches: true), Key(key: "1235", value: "", matches: false),
                            Key(key: "120000", value: "", matches: false, gap: true)],
                     computed: 0, kept: 1, pages: 4, node: "Index Scan", tablePages: 1_023, hits: [10]),
    ]
}
