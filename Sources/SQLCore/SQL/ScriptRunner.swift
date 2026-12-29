import Foundation
import LearnCore

/// Um comando executado: o que voltou ou o erro, e quanto demorou.
public struct StatementRun: Hashable, Sendable, Identifiable {
    public let index: Int
    public let sql: String
    /// Onde o comando começa no script (UTF-16).
    public let start: Int
    /// O começo do comando, como foi escrito.
    public let words: String
    public var result: PGResult?
    /// Total de linhas, antes do corte para exibição.
    public var total: Int = 0
    public var error: PGError?
    public var ms: Double = 0

    public var id: Int { index }

    /// "SELECT 3", "UPDATE 1"…
    public var command: String { result?.command ?? "" }
}

public enum RunMode: String, Sendable, Codable {
    /// Dentro de BEGIN … ROLLBACK: nada fica gravado.
    case rollback
    /// Dentro de BEGIN … COMMIT.
    case commit
    /// Como veio: o script controla a transação (ou tem comandos que não rodam numa).
    case raw
}

/// Um script inteiro executado comando a comando.
public struct ScriptRun: Hashable, Sendable {
    public var statements: [StatementRun] = []
    public var error: PGError?
    /// Comando que falhou, com a posição dele no script.
    public var errorStatement: StatementRun?
    public var mode: RunMode = .rollback
    public var notices: [String] = []
    public var ms: Double = 0
    /// Rodou numa cópia da loja, descartada depois: nada do que o script gravou ficou.
    public var inCopy = false
    /// O script gravou no banco em que rodou.
    public var kept = false
    /// Plano (EXPLAIN ANALYZE, FORMAT JSON) da última consulta ou escrita, quando pedido.
    public var plan: Plan?
    public var planSQL: String?
    public var planError: String?
    /// Falha na preparação do cenário, que não é culpa do código do usuário.
    public var internalError: String?

    public init() {}

    /// Só o que veio do código do aluno, os primeiros `length` caracteres do script; com
    /// `keepingResults`, também os resultados do que o corretor rodou depois.
    func ofAnswer(_ length: Int, keepingResults: Bool) -> ScriptRun {
        var out = self
        out.statements.removeAll { $0.start >= length && $0.error == nil && !(keepingResults && $0.result?.hasRows == true) }
        return out
    }

    /// O script fez COMMIT, e ele valeu só dentro da transação que o app desfez.
    public var undidCommit: Bool { mode == .rollback && statements.contains { $0.command == "COMMIT" } }

    /// O último resultado com colunas: é ele que os exercícios comparam.
    public var last: PGResult? { statements.last { $0.result?.hasRows == true }?.result }
}

extension AppLanguage {
    /// Um prazo em segundos: 3500 ms é "3,5 s".
    public func seconds(ms: Int) -> String {
        (Double(ms) / 1000).formatted(.number.precision(.fractionLength(0...1)).locale(locale)) + " s"
    }
}

func nowMs() -> Double { Double(DispatchTime.now().uptimeNanoseconds) / 1_000_000 }

/// BEGIN, COMMIT e ROLLBACK do aluno dentro da transação que o app desfaz no fim. O ROLLBACK desfaz de
/// verdade o que veio depois do BEGIN, com um savepoint no lugar dele, e o COMMIT confere as constraints
/// adiadas. Sem ROLLBACK no script não há savepoint, e o `xmin` das linhas é o da transação de fora.
struct NestedTransaction {
    private static let savepoint = "app_begin"
    private let undoes: Bool
    private var open = false

    init(_ statements: [Statement]) { undoes = statements.contains { SQLText.undoesTx($0.text) } }

    /// Um comando do script: os que não controlam a transação vão direto para o servidor.
    mutating func execute(_ text: String, on c: PGConnection) throws -> (result: PGResult, notices: [String]) {
        guard SQLText.isTxControl(text) else { return try c.execNow(text) }
        if SQLText.opensTx(text) {
            guard !open else { return (PGResult(command: "BEGIN"), ["WARNING:  there is already a transaction in progress"]) }
            if undoes { try c.execNow("SAVEPOINT \(Self.savepoint)") }
            open = true
            return (PGResult(command: "BEGIN"), [])
        }
        let undo = SQLText.undoesTx(text)
        let result = PGResult(command: undo ? "ROLLBACK" : "COMMIT")
        guard open else { return (result, ["WARNING:  there is no transaction in progress"]) }
        open = false
        if undo {
            try c.execNow("ROLLBACK TO SAVEPOINT \(Self.savepoint)")
        } else {
            // Desfeito em seguida: o SET CONSTRAINTS valeria também para o que vem depois do COMMIT.
            try c.execNow("SAVEPOINT app_commit; SET CONSTRAINTS ALL IMMEDIATE; ROLLBACK TO SAVEPOINT app_commit; RELEASE SAVEPOINT app_commit")
        }
        if undoes { try c.execNow("RELEASE SAVEPOINT \(Self.savepoint)") }
        return (result, [])
    }
}

public enum ScriptRunner {
    public static let displayLimit = 500

    /// O prazo de cada comando de um exemplo do guia: uma recursão sem fim não prende o banco. Um
    /// exemplo que mexe no próprio `statement_timeout` roda com o valor padrão do servidor, que ele mostra.
    public static func exampleTimeout(_ sql: String) -> Int? {
        sql.localizedCaseInsensitiveContains("statement_timeout") ? nil : 60_000
    }

    /// Roda um script dentro de BEGIN … ROLLBACK (ou COMMIT), comando a comando. Se o script
    /// controla a própria transação ou tem comandos que não rodam numa (VACUUM, CREATE INDEX
    /// CONCURRENTLY), roda como veio. `setup` prepara o cenário antes, sem entrar no resultado.
    /// Com `nestsTx`, BEGIN, COMMIT e ROLLBACK valem dentro da transação do app (`NestedTransaction`),
    /// e só um comando que não roda numa faz o script rodar como veio. Com `alwaysUndo` nem ele: nada
    /// fica gravado, e um VACUUM falha com o erro do próprio PostgreSQL.
    public static func run(_ c: PGConnection, _ sql: String, searchPath: String = "public", setup: String = "", mode: RunMode = .rollback, alwaysUndo: Bool = false,
                           nestsTx: Bool = false, limit: Int = displayLimit, continueOnError: Bool = false, timeoutMs: Int? = nil) throws -> ScriptRun {
        let stmts = SQLText.split(sql)
        guard !stmts.isEmpty else { return ScriptRun() }
        let asWritten = nestsTx ? stmts.contains { SQLText.needsNoTx($0.text) } : SQLText.runsAsWritten(stmts)
        let actual: RunMode = alwaysUndo ? .rollback : asWritten ? .raw : mode
        let first = actual == .rollback ? nil : nextTransaction(c)
        var res = try steps(c, stmts, searchPath: searchPath, setup: setup, mode: actual, keepsSession: mode == .commit && !alwaysUndo,
                            limit: limit, continueOnError: continueOnError, timeoutMs: timeoutMs)
        if let first { res.kept = hasCommitted(c, since: first) }
        return res
    }

    /// O número que a próxima transação que gravar vai receber.
    private static func nextTransaction(_ c: PGConnection) -> String? {
        (try? c.execNow("SELECT pg_snapshot_xmax(pg_current_snapshot())"))?.result.rows.first?.first ?? nil
    }

    /// Se alguma transação que gravou, da `first` em diante, terminou em COMMIT.
    private static func hasCommitted(_ c: PGConnection, since first: String) -> Bool {
        (try? c.execNow("""
            SELECT EXISTS (SELECT FROM generate_series(\(first)::numeric, pg_snapshot_xmax(pg_current_snapshot())::text::numeric - 1) AS x
                           WHERE pg_xact_status(x::text::xid8) = 'committed')
            """))?.result.rows.first?.first == "t"
    }

    private static func steps(_ c: PGConnection, _ stmts: [Statement], searchPath: String, setup: String, mode: RunMode, keepsSession: Bool,
                              limit: Int, continueOnError: Bool, timeoutMs: Int?) throws -> ScriptRun {
        var res = ScriptRun()
        res.mode = mode
        let t0 = nowMs()
        var nested = NestedTransaction(stmts)
        defer {
            if mode == .commit, res.error == nil { _ = try? c.execNow("COMMIT") }
            else if mode != .raw || stmts.contains(where: { SQLText.isTxControl($0.text) }) { _ = try? c.execNow("ROLLBACK") }
            // O ROLLBACK não desfaz um PREPARE nem um advisory lock de sessão: rodar de novo daria 42P05.
            // Fora de uma transação, nem um SET.
            if !keepsSession, mode == .raw {
                _ = try? c.execNow("DISCARD ALL")
            } else if !keepsSession {
                _ = try? c.execNow("DEALLOCATE ALL")
                _ = try? c.execNow("SELECT pg_advisory_unlock_all()")
            }
            if timeoutMs != nil { _ = try? c.execNow("SET statement_timeout = 0") }
        }
        try c.execNow("SET search_path TO \(searchPath)")
        if let timeoutMs { try c.execNow("SET statement_timeout = \(timeoutMs)") }
        if mode != .raw { try c.execNow("BEGIN") }
        if !setup.isEmpty {
            do { try execScript(c, setup) } catch let e as PGError {
                res.internalError = e.message
                return res
            }
        }
        for (k, s) in stmts.enumerated() {
            var entry = StatementRun(index: k, sql: s.text, start: s.start, words: SQLText.excerpt(s.text))
            let e0 = nowMs()
            do {
                let (r, notices) = mode == .raw ? try c.execNow(s.text) : try nested.execute(s.text, on: c)
                res.notices += notices
                entry.total = r.rows.count
                var shown = r
                if r.rows.count > limit { shown.rows = Array(r.rows.prefix(limit)) }
                entry.result = shown
            } catch let e as PGError {
                entry.error = e
                if res.error == nil { res.error = e; res.errorStatement = entry }
            }
            entry.ms = nowMs() - e0
            res.statements.append(entry)
            if entry.error != nil, !continueOnError { break }
        }
        res.ms = nowMs() - t0
        return res
    }

    /// Roda um script sem gravar nada e, se ele terminar numa consulta ou numa escrita, mede o plano
    /// dela com EXPLAIN ANALYZE. O comando é desfeito antes da medição: um DELETE medido depois de
    /// rodar já não acharia as linhas. É o "Experimentar" dos exercícios e o editor de consultas.
    public static func tryRun(_ c: PGConnection, _ sql: String, searchPath: String = "public", prep: String = "", setup: String = "",
                              explain: Bool = true, analyzeOptions: String = "ANALYZE, BUFFERS", limit: Int = displayLimit,
                              timeoutMs: Int? = nil, language: AppLanguage = .en) throws -> ScriptRun {
        var stmts = SQLText.split(sql)
        let candidate = explain ? SQLText.explainTarget(stmts) : nil
        // O COMMIT ou o ROLLBACK depois do comando medido soltaria o savepoint da medição.
        if let candidate { stmts = stmts[...candidate] + stmts[(candidate + 1)...].filter { !SQLText.isTxControl($0.text) } }
        var nested = NestedTransaction(stmts)
        var res = ScriptRun()
        guard !stmts.isEmpty else { return res }
        let t0 = nowMs()
        try c.execNow("BEGIN")
        defer {
            _ = try? c.execNow("ROLLBACK")
            _ = try? c.execNow("DEALLOCATE ALL")
        }
        try c.execNow("SET LOCAL search_path TO \(searchPath)")
        if let timeoutMs { try c.execNow("SET LOCAL statement_timeout = \(timeoutMs)") }
        do {
            if !prep.isEmpty { try execScript(c, prep) }
            if !setup.isEmpty { try execScript(c, setup) }
        } catch let e as PGError {
            res.internalError = language.t("Scenario setup failed: \(e.message)", "A preparação do cenário falhou: \(e.message)")
            return res
        }
        var measured: String?
        for (k, s) in stmts.enumerated() {
            var entry = StatementRun(index: k, sql: s.text, start: s.start, words: SQLText.excerpt(s.text))
            if k == candidate { try c.execNow("SAVEPOINT plano") }
            let e0 = nowMs()
            do {
                let (r, notices) = try nested.execute(s.text, on: c)
                res.notices += notices
                entry.total = r.rows.count
                var shown = r
                if r.rows.count > limit { shown.rows = Array(r.rows.prefix(limit)) }
                entry.result = shown
                if k == candidate { measured = s.text } else if !r.hasRows { measured = nil }
            } catch let e as PGError {
                entry.error = e
                if res.error == nil { res.error = e; res.errorStatement = entry }
            }
            entry.ms = nowMs() - e0
            res.statements.append(entry)
            if entry.error != nil { measured = nil; break }
        }
        if let q = measured {
            do {
                try c.execNow("ROLLBACK TO SAVEPOINT plano")
                let r = try c.execNow("EXPLAIN (\(analyzeOptions), FORMAT JSON) " + trimSemicolon(q)).result
                res.plan = r.rows.first?.first.flatMap { $0 }.flatMap(Plan.init(json:))
                res.planSQL = q
            } catch let e as PGError {
                res.planError = e.message
            }
        }
        res.ms = nowMs() - t0
        return res
    }

    /// Roda cada comando de um script de preparação; o primeiro erro interrompe.
    public static func execScript(_ c: PGConnection, _ sql: String) throws {
        for s in SQLText.split(sql) { try c.execNow(s.text) }
    }

    static func trimSemicolon(_ s: String) -> String {
        s.replacingOccurrences(of: #";\s*$"#, with: "", options: .regularExpression)
    }
}
