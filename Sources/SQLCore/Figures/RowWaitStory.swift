/// Quatro sessões no mesmo `UPDATE` da mesma linha, com os dois locks por onde se espera: o `transactionid`
/// de quem tem a linha e o `tuple`, que guarda o lugar do próximo.
///
/// Os momentos são montados à mão porque quem acorda não segue a fila: solta o `tuple` da versão velha e
/// espera pela transação que ficou com a nova. O teste compara cada um com o `pg_locks`.
public struct RowWaitStory: Sendable {
    /// A versão da linha que vale para quem chega.
    public struct Version: Sendable, Equatable {
        public let item: Int
        public let balance: Int
        /// A sessão cujo xid está no `xmax`.
        public let xmax: String?
    }

    public static let transaction = "transactionid"
    public static let tuple = "tuple"

    public let script: LockScript
    public let versions: [Version]

    public init() {
        let sql = "UPDATE accounts SET balance = balance + 1 WHERE id = 1"
        let has = LockMode.table(.exclusive), awaits = LockMode.table(.share)
        var table = LockTable(), waiting: [String: Int] = [:], open: Set<String> = []
        var steps: [LockScript.Step] = [], moments: [LockScript.Moment] = []
        func record(_ session: String, _ sql: String, _ action: LockScript.Action, woken: [String] = []) {
            steps.append(.init(session, sql, action))
            moments.append(.init(table: table, waiting: waiting, open: open, woken: woken))
        }

        table.request("A", Self.transaction, has)
        open.insert("A")
        record("A", sql, .run)
        for session in ["B", "C", "D"] {
            open.insert(session)
            waiting[session] = steps.count
            if table.request(session, Self.tuple, has) { table.request(session, Self.transaction, awaits) }
            record(session, sql, .run)
        }

        // A termina. B grava a versão nova e solta o `tuple` da velha; C e D seguem a cadeia e param na transação de B.
        for session in ["A", "B", "C", "D"] { table.release(session) }
        table.request("B", Self.transaction, has)
        table.request("C", Self.tuple, has)
        for session in ["C", "D"] { table.request(session, Self.transaction, awaits) }
        open.remove("A")
        waiting["B"] = nil
        record("A", "COMMIT", .end, woken: ["B"])

        // B termina e os dois acordam juntos. Na gravação, D gravou primeiro.
        for session in ["B", "C", "D"] { table.release(session) }
        table.request("D", Self.transaction, has)
        table.request("C", Self.tuple, has)
        table.request("C", Self.transaction, awaits)
        open.remove("B")
        waiting["D"] = nil
        record("B", "COMMIT", .end, woken: ["D"])

        for session in ["C", "D"] { table.release(session) }
        table.request("C", Self.transaction, has)
        open.remove("D")
        waiting["C"] = nil
        record("D", "COMMIT", .end, woken: ["C"])

        script = LockScript(sessions: ["A", "B", "C", "D"], steps, moments: moments)
        versions = [Version(item: 1, balance: 1_000, xmax: "A")] + (0..<3).map { _ in Version(item: 1, balance: 1_000, xmax: "A") }
            + [Version(item: 2, balance: 1_001, xmax: "B"), Version(item: 3, balance: 1_002, xmax: "D"), Version(item: 4, balance: 1_003, xmax: "C")]
    }
}
