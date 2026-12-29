/// Um `CREATE INDEX CONCURRENTLY` com a aplicação andando: que linhas já estão no índice, e o que o catálogo diz dele.
public struct IndexBuildStory: Sendable {
    /// Onde o comando é cancelado.
    public enum Cancel: String, CaseIterable, Sendable { case never, first, last }

    /// Os objetos que se esperam, só para a `LockTable`: a figura não os mostra.
    private static let table = "tabela", writer = "transação de A", snapshot = "snapshot de D"

    public struct Moment: Sendable, Equatable {
        public var table: [Int]
        public var index: [Int] = []
        /// `pg_index.indisready`: quem escreve na tabela mantém o índice.
        public var ready = false
        /// `pg_index.indisvalid`: o planner pode usá-lo.
        public var valid = false
        public var exists = false
    }

    public let script: LockScript
    public let moments: [Moment]
    public let cancel: Cancel

    public init(cancel: Cancel) {
        self.cancel = cancel
        var now = Moment(table: [1, 2, 3, 4, 5])
        var steps: [LockScript.Step] = [], moments: [Moment] = []
        func add(_ session: String, _ sql: String, _ action: LockScript.Action, _ change: (inout Moment) -> Void = { _ in }) {
            change(&now)
            steps.append(.init(session, sql, action))
            moments.append(now)
        }
        func insert(_ row: Int) {
            add("C", "INSERT INTO pedidos VALUES (\(row))", .request([(Self.table, .table(.rowExclusive))], alone: true)) {
                $0.table.append(row)
                if $0.ready { $0.index.append(row) }
            }
        }
        add("D", "BEGIN ISOLATION LEVEL REPEATABLE READ; SELECT count(*) FROM produtos", .request([(Self.snapshot, .table(.exclusive))]))
        add("A", "BEGIN; INSERT INTO pedidos VALUES (6)", .request([(Self.table, .table(.rowExclusive)), (Self.writer, .table(.exclusive))])) { $0.table.append(6) }
        add("B", "CREATE INDEX CONCURRENTLY ON pedidos (status)",
            .request([(Self.table, .table(.shareUpdateExclusive)), (Self.writer, .table(.share))])) { $0.exists = true }
        insert(7)
        if cancel == .first {
            add("B", "", .fail("57014", aborts: true))
            insert(8)
        } else {
            add("A", "COMMIT", .end) { $0.index = $0.table }
            insert(8)
            add("B", "", .run) { $0.ready = true }
            insert(9)
            add("B", "", .request([(Self.snapshot, .table(.share))])) { $0.index = $0.table }
            if cancel == .last {
                add("B", "", .fail("57014", aborts: true))
                insert(10)
            } else {
                add("D", "COMMIT", .end) { $0.valid = true }
            }
        }
        script = LockScript(sessions: ["A", "B", "C", "D"], steps)
        self.moments = moments
    }
}
