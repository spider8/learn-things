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
    /// Quantos BEGIN/COMMIT/ROLLBACK foram ignorados.
    public var droppedTx = 0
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

    /// O último resultado com colunas: é ele que os exercícios comparam.
    public var last: PGResult? { statements.last { $0.result?.hasRows == true }?.result }
}

func nowMs() -> Double { Double(DispatchTime.now().uptimeNanoseconds) / 1_000_000 }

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
    /// Com `alwaysUndo` nada fica gravado: o BEGIN e o COMMIT do script são ignorados, e um VACUUM
    /// falha com o erro do próprio PostgreSQL.
    public static func run(_ c: PGConnection, _ sql: String, searchPath: String = "public", setup: String = "", mode: RunMode = .rollback, alwaysUndo: Bool = false,
                           limit: Int = displayLimit, continueOnError: Bool = false, timeoutMs: Int? = nil) throws -> ScriptRun {
        let all = SQLText.split(sql)
        let stmts = alwaysUndo ? all.filter { !SQLText.isTxControl($0.text) } : all
        var res = ScriptRun()
        res.droppedTx = all.count - stmts.count
        guard !stmts.isEmpty else { return res }
        let t0 = nowMs()
        let controls = stmts.contains { SQLText.isTxControl($0.text) }
        let keepsSession = mode == .commit && !alwaysUndo
        let mode = alwaysUndo ? .rollback : SQLText.runsAsWritten(stmts) ? .raw : mode
        res.mode = mode
        defer {
            if mode == .commit, res.error == nil { _ = try? c.execNow("COMMIT") }
            else if mode != .raw || controls { _ = try? c.execNow("ROLLBACK") }
            // O ROLLBACK não desfaz um PREPARE nem um advisory lock de sessão: rodar de novo daria 42P05.
            if !keepsSession {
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
                let (r, notices) = try c.execNow(s.text)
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
        let all = SQLText.split(sql)
        let stmts = all.filter { !SQLText.isTxControl($0.text) }
        var res = ScriptRun()
        res.droppedTx = all.count - stmts.count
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
        let candidate = explain ? stmts.lastIndex { SQLText.isExplainable($0.text) } : nil
        var measured: String?
        for (k, s) in stmts.enumerated() {
            var entry = StatementRun(index: k, sql: s.text, start: s.start, words: SQLText.excerpt(s.text))
            if k == candidate { try c.execNow("SAVEPOINT plano") }
            let e0 = nowMs()
            do {
                let (r, notices) = try c.execNow(s.text)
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
