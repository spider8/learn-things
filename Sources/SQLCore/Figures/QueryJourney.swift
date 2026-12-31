/// A query stage by stage: the form each one receives and, if there is an error, where it stops.
/// The forms are a summary of the trees from `debug_print_parse`, `debug_print_rewritten`, and
/// `EXPLAIN`.
public struct QueryJourney: Sendable {
    public enum Station: Int, CaseIterable, Sendable { case parser, analyzer, rewriter, planner, executor }

    public enum Kind: Sendable { case structure, relation, column, constant, op, word }

    /// What a stage found out about a node.
    public enum Fact: Equatable, Sendable {
        case role(String), relation, view, column(Int, String), type(String), rows(cost: String, Int)
    }

    public struct Node: Equatable, Sendable {
        public let depth: Int, code: String, kind: Kind, fact: Fact?

        init(_ depth: Int, _ code: String, _ kind: Kind, _ fact: Fact? = nil) {
            self.depth = depth
            self.code = code
            self.kind = kind
            self.fact = fact
        }
    }

    public enum Form: Equatable, Sendable {
        case text
        case tree([Node])
        case rows([String], total: Int)
    }

    public struct Failure: Equatable, Sendable {
        public let state: String, message: String
        /// The node (or the word of the text) where the stage stopped.
        public let node: Int?, word: String?
    }

    public let sql: String
    /// The text and, after it, what came out of each stage passed.
    public let forms: [Form]
    public let failure: Failure?

    public var stop: Station? { failure == nil ? nil : Station(rawValue: forms.count - 1) }

    init(_ sql: String, _ forms: [Form], fails state: String? = nil, _ message: String = "", node: Int? = nil, word: String? = nil) {
        self.sql = sql
        self.forms = [.text] + forms
        failure = state.map { Failure(state: $0, message: message, node: node, word: word) }
    }

    public static let all = [found, misspelled, missing, badLiteral, view, constant, limited(6), limited(7)]

    private static let found: QueryJourney = {
        let query = Form.tree([
            Node(0, "Query", .structure), Node(1, "name", .column, .column(2, "text")), Node(1, "products", .relation, .relation),
            Node(1, "int4eq", .op, .role("integer = integer")), Node(2, "id", .column, .column(1, "integer")), Node(2, "3", .constant, .type("integer")),
        ])
        return QueryJourney("SELECT name FROM products WHERE id = 3", [
            .tree([
                Node(0, "SelectStmt", .structure), Node(1, "name", .word, .role("targetList")), Node(1, "products", .word, .role("fromClause")),
                Node(1, "=", .word, .role("whereClause")), Node(2, "id", .word), Node(2, "3", .word),
            ]),
            query, query,
            .tree([Node(0, "Seq Scan on products", .relation, .rows(cost: "1.43", 1)), Node(1, "Filter: id = 3", .op)]),
            .rows(["Notebook Gamer X"], total: 1),
        ])
    }()

    private static let misspelled = QueryJourney("SELECT * FORM table_that_does_not_exist", [], fails: "42601", "syntax error at or near \"FORM\"", word: "FORM")

    private static let missing = QueryJourney("SELECT * FROM table_that_does_not_exist", [
        .tree([Node(0, "SelectStmt", .structure), Node(1, "*", .word, .role("targetList")), Node(1, "table_that_does_not_exist", .word, .role("fromClause"))]),
    ], fails: "42P01", "relation \"table_that_does_not_exist\" does not exist", node: 2)

    private static let badLiteral = QueryJourney("SELECT * FROM products WHERE false AND price > 'abc'", [
        .tree([
            Node(0, "SelectStmt", .structure), Node(1, "*", .word, .role("targetList")), Node(1, "products", .word, .role("fromClause")),
            Node(1, "AND", .word, .role("whereClause")), Node(2, "false", .word), Node(2, ">", .word), Node(3, "price", .word), Node(3, "'abc'", .word),
        ]),
    ], fails: "22P02", "invalid input syntax for type numeric: \"abc\"", node: 7)

    private static let view = QueryJourney("SELECT name, count(*) FROM v_delivered_sp GROUP BY name", [
        .tree([
            Node(0, "SelectStmt", .structure), Node(1, "name", .word, .role("targetList")), Node(1, "count(*)", .word, .role("targetList")),
            Node(1, "v_delivered_sp", .word, .role("fromClause")), Node(1, "name", .word, .role("groupClause")),
        ]),
        .tree([
            Node(0, "Query", .structure), Node(1, "name", .column, .column(4, "text")), Node(1, "count(*)", .op, .type("bigint")),
            Node(1, "v_delivered_sp", .relation, .view), Node(1, "GROUP BY name", .structure),
        ]),
        .tree([
            Node(0, "Query", .structure), Node(1, "name", .column, .column(4, "text")), Node(1, "count(*)", .op, .type("bigint")),
            Node(1, "v_delivered_sp", .structure, .role("subquery")), Node(2, "state = 'SP'", .op), Node(2, "v_delivered", .structure, .role("subquery")),
            Node(3, "status = 'entregue'", .op), Node(3, "orders", .relation, .relation), Node(3, "customers", .relation, .relation), Node(1, "GROUP BY name", .structure),
        ]),
        .tree([
            Node(0, "HashAggregate", .structure, .rows(cost: "7.42", 9)), Node(1, "Hash Join", .structure, .rows(cost: "7.05", 56)),
            Node(2, "Seq Scan on orders", .relation, .rows(cost: "5.00", 188)), Node(3, "status = 'entregue'", .op),
            Node(2, "Seq Scan on customers", .relation, .rows(cost: "1.38", 9)), Node(3, "state = 'SP'", .op),
        ]),
        .rows(["Ana Souza · 7", "Yasmin Correia · 8", "Alice Fonseca · 5"], total: 8),
    ])

    private static let constant: QueryJourney = {
        let query = Form.tree([
            Node(0, "Query", .structure), Node(1, "int4div", .op, .role("integer / integer")), Node(2, "1", .constant, .type("integer")), Node(2, "0", .constant, .type("integer")),
            Node(1, "products", .relation, .relation), Node(1, "false", .constant, .type("boolean")),
        ])
        return QueryJourney("SELECT 1 / 0 FROM products WHERE false", [
            .tree([
                Node(0, "SelectStmt", .structure), Node(1, "/", .word, .role("targetList")), Node(2, "1", .word), Node(2, "0", .word),
                Node(1, "products", .word, .role("fromClause")), Node(1, "false", .word, .role("whereClause")),
            ]),
            query, query,
        ], fails: "22012", "division by zero", node: 1)
    }()

    private static func limited(_ limit: Int) -> QueryJourney {
        let query = Form.tree([
            Node(0, "Query", .structure), Node(1, "id", .column, .column(1, "integer")), Node(1, "int4div", .op, .role("integer / integer")),
            Node(2, "100", .constant, .type("integer")), Node(2, "stock", .column, .column(5, "integer")),
            Node(1, "products", .relation, .relation), Node(1, "LIMIT \(limit)", .structure),
        ])
        let forms: [Form] = [
            .tree([
                Node(0, "SelectStmt", .structure), Node(1, "id", .word, .role("targetList")), Node(1, "/", .word, .role("targetList")), Node(2, "100", .word), Node(2, "stock", .word),
                Node(1, "products", .word, .role("fromClause")), Node(1, "\(limit)", .word, .role("limitCount")),
            ]),
            query, query,
            .tree([Node(0, "Limit", .structure, .rows(cost: limit == 6 ? "0.25" : "0.29", limit)), Node(1, "Seq Scan on products", .relation, .rows(cost: "1.43", 34)), Node(2, "id, 100 / stock", .op)]),
        ]
        let sql = "SELECT id, 100 / stock FROM products LIMIT \(limit)"
        return limit == 6
            ? QueryJourney(sql, forms + [.rows(["1 · 8", "2 · 5", "3 · 20", "4 · 0", "5 · 1", "6 · 4"], total: 6)])
            : QueryJourney(sql, forms, fails: "22012", "division by zero", node: 2)
    }
}

/// The queries of the challenge: how far each one gets.
public struct StageGuess: Sendable {
    public let sql: String
    /// Nil: reaches the end.
    public let stop: QueryJourney.Station?
    public let state: String

    public static let all = [
        StageGuess(sql: "SELECT name, sum(stock) FROM products", stop: .analyzer, state: "42803"),
        StageGuess(sql: "SELECT name::int FROM products", stop: .executor, state: "22P02"),
        StageGuess(sql: "SELECT name FROM products WHERE id = 3 AND", stop: .parser, state: "42601"),
        StageGuess(sql: "SELECT name FROM products WHERE id = '3'", stop: nil, state: "00000"),
        StageGuess(sql: "SELECT name FROM products WHERE id = 'x'", stop: .analyzer, state: "22P02"),
        StageGuess(sql: "SELECT CASE WHEN stock > 0 THEN 1 ELSE 1 / 0 END FROM products", stop: .planner, state: "22012"),
        StageGuess(sql: "SELECT 100 / (stock - 12) FROM products WHERE id = 2", stop: nil, state: "00000"),
        StageGuess(sql: "INSERT INTO categories (id, name) VALUES (1, 'Nova')", stop: .executor, state: "23505"),
    ]
}
