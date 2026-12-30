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
    /// Os avisos que o servidor mandou enquanto ele rodava.
    public var notices: [String] = []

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
    /// O script abriu uma transação e não a fechou: o que ela tinha feito foi desfeito no fim.
    public var leftOpen = false
    /// Os modos que um BEGIN do script pediu e que não valeram dentro da transação do app ("ISOLATION LEVEL SERIALIZABLE").
    public var unmetModes: [String] = []
    /// O que o script foi olhar e o COMMIT imitado deixou diferente.
    public var commitGaps: [CommitGap] = []
    /// O que ele mudou fora do banco, no servidor, e ficou.
    public var serverChanges: Set<ServerState.Kind> = []
    /// Plano (EXPLAIN ANALYZE, FORMAT JSON) da última consulta ou escrita, quando pedido.
    public var plan: Plan?
    public var planSQL: String?
    public var planError: String?
    /// Falha na preparação do cenário, que não é culpa do código do usuário.
    public var internalError: String?

    public init() {}

    /// Só o que veio do código do aluno, os primeiros `length` caracteres do script; com
    /// `keepingResults`, também os resultados do que o corretor rodou depois. Os avisos dele nunca.
    func ofAnswer(_ length: Int, keepingResults: Bool) -> ScriptRun {
        var out = self
        out.notices = statements.filter { $0.start < length }.flatMap(\.notices)
        out.statements.removeAll { $0.start >= length && $0.error == nil && !(keepingResults && $0.result?.hasRows == true) }
        return out
    }

    /// O script fez COMMIT, e ele valeu só dentro da transação que o app desfez.
    public var undidCommit: Bool { mode == .rollback && statements.contains { $0.command == "COMMIT" } }

    /// Um COPY gravou um arquivo, que nem o ROLLBACK nem a restauração da loja apagam.
    public var wroteFile: Bool {
        statements.contains { $0.command.hasPrefix("COPY") && $0.sql.contains(/\bto\s+(e?'|\$|program\b)/.ignoresCase()) }
    }

    /// Só rodando como foi escrito, na cópia, o script mostra o que mostraria num servidor.
    public var needsRealCommit: Bool { !unmetModes.isEmpty || !commitGaps.isEmpty }

    /// A cópia é da loja original, e nela falta o que o aluno gravou na dele. A tabela ON COMMIT DROP falta com razão.
    public func missesWhatExists(in run: ScriptRun) -> Bool {
        guard run.error == nil, let code = error?.code, !run.commitGaps.contains(.temporaryTable) else { return false }
        return ["42P01", "42703", "42704", "42883", "3F000"].contains(code)
    }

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
    /// fica gravado, e um VACUUM falha com o erro do próprio PostgreSQL. `keepsLocals` é do corretor, que
    /// confere a resposta como se ainda estivesse na transação dela.
    public static func run(_ c: PGConnection, _ sql: String, searchPath: String = "public", setup: String = "", mode: RunMode = .rollback, alwaysUndo: Bool = false,
                           nestsTx: Bool = false, keepsLocals: Bool = false, limit: Int = displayLimit, continueOnError: Bool = false, timeoutMs: Int? = nil) throws -> ScriptRun {
        let stmts = SQLText.split(sql)
        guard !stmts.isEmpty else { return ScriptRun() }
        let asWritten = nestsTx ? stmts.contains { SQLText.needsNoTx($0.text) } : SQLText.runsAsWritten(stmts)
        let actual: RunMode = alwaysUndo ? .rollback : asWritten ? .raw : mode
        let first = actual == .rollback ? nil : nextTransaction(c)
        let server = actual == .rollback ? nil : try? ServerState(c)
        var res = try steps(c, stmts, searchPath: searchPath, setup: setup, mode: actual, keepsSession: mode == .commit && !alwaysUndo,
                            keepsLocals: keepsLocals, limit: limit, continueOnError: continueOnError, timeoutMs: timeoutMs)
        if let first { res.kept = hasCommitted(c, since: first) }
        if let server, let now = try? ServerState(c) { res.serverChanges = now.changes(since: server) }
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
                              keepsLocals: Bool, limit: Int, continueOnError: Bool, timeoutMs: Int?) throws -> ScriptRun {
        var res = ScriptRun()
        res.mode = mode
        let t0 = nowMs()
        var nested = NestedTransaction(stmts, hasSetup: !setup.isEmpty, keepsLocals: keepsLocals, continues: continueOnError)
        defer {
            if mode == .commit, res.error == nil { _ = try? c.execNow("COMMIT") }
            else if mode == .rollback { nested.close(on: c) }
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
        if mode != .raw { try nested.open(on: c) }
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
                entry.notices = notices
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
        res.unmetModes = nested.unmet
        res.commitGaps = nested.gaps
        res.leftOpen = mode == .raw && leavesWork(c, res.statements)
        res.ms = nowMs() - t0
        return res
    }

    /// Se há uma transação aberta com algo a perder. A que só leu, ou a que um AND CHAIN acabou de abrir, não tem.
    private static func leavesWork(_ c: PGConnection, _ statements: [StatementRun]) -> Bool {
        guard c.isInTransaction else { return false }
        if c.isInFailedTransaction {
            // Nela o servidor não responde mais nada: valem as etiquetas do que rodou depois do último BEGIN.
            return statements.reversed().prefix { !SQLText.isTxControl($0.sql) }
                .contains { $0.error == nil && $0.command.contains(/^(INSERT|UPDATE|DELETE|MERGE|COPY|CREATE|ALTER|DROP|TRUNCATE)\b/) }
        }
        return (try? c.execNow("SELECT pg_catalog.pg_current_xact_id_if_assigned() IS NOT NULL"))?.result.rows == [["t"]]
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
        let prologue = ["SET LOCAL search_path TO \(searchPath)"] + (timeoutMs.map { ["SET LOCAL statement_timeout = \($0)"] } ?? [])
        var nested = NestedTransaction(stmts, prologue: prologue, hasSetup: !prep.isEmpty || !setup.isEmpty)
        var res = ScriptRun()
        guard !stmts.isEmpty else { return res }
        let t0 = nowMs()
        try nested.open(on: c)
        defer {
            nested.close(on: c)
            _ = try? c.execNow("DEALLOCATE ALL")
        }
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
                entry.notices = notices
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
        res.unmetModes = nested.unmet
        res.commitGaps = nested.gaps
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
