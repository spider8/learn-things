import Foundation
import LearnCore

/// An executed command: what came back or the error, and how long it took.
public struct StatementRun: Hashable, Sendable, Identifiable {
    public let index: Int
    public let sql: String
    /// Where the command starts in the script (UTF-16).
    public let start: Int
    /// The beginning of the command, as it was written.
    public let words: String
    public var result: PGResult?
    /// Total rows, before truncating for display.
    public var total: Int = 0
    public var error: PGError?
    public var ms: Double = 0
    /// The notices the server sent while it ran.
    public var notices: [String] = []

    public var id: Int { index }

    /// "SELECT 3", "UPDATE 1"…
    public var command: String { result?.command ?? "" }
}

public enum RunMode: String, Sendable, Codable {
    /// Inside BEGIN … ROLLBACK: nothing is saved.
    case rollback
    /// Inside BEGIN … COMMIT.
    case commit
    /// As is: the script controls the transaction (or has commands that don't run in one).
    case raw
}

/// A whole script executed command by command.
public struct ScriptRun: Hashable, Sendable {
    public var statements: [StatementRun] = []
    public var error: PGError?
    /// Command that failed, with its position in the script.
    public var errorStatement: StatementRun?
    public var mode: RunMode = .rollback
    public var notices: [String] = []
    public var ms: Double = 0
    /// It ran in a copy of the store, discarded afterwards: nothing the script wrote remains.
    public var inCopy = false
    /// The script wrote to the database it ran in.
    public var kept = false
    /// The script opened a transaction and didn't close it: what it had done was undone at the end.
    public var leftOpen = false
    /// The modes a BEGIN of the script asked for and that didn't apply inside the app's transaction
    /// ("ISOLATION LEVEL SERIALIZABLE").
    public var unmetModes: [String] = []
    /// What the script went looking at and the imitated COMMIT left different.
    public var commitGaps: [CommitGap] = []
    /// What it changed outside the database, on the server, and that stayed.
    public var serverChanges: Set<ServerState.Kind> = []
    /// Plan (EXPLAIN ANALYZE, FORMAT JSON) of the last query or write, when requested.
    public var plan: Plan?
    public var planSQL: String?
    public var planError: String?
    /// Failure in setting up the scenario, which isn't the user's code's fault.
    public var internalError: String?

    public init() {}

    /// Only what came from the learner's code, the first `length` characters of the script; with
    /// `keepingResults`, also the results of what the grader ran afterwards. Never its notices.
    func ofAnswer(_ length: Int, keepingResults: Bool) -> ScriptRun {
        var out = self
        out.notices = statements.filter { $0.start < length }.flatMap(\.notices)
        out.statements.removeAll { $0.start >= length && $0.error == nil && !(keepingResults && $0.result?.hasRows == true) }
        return out
    }

    /// The script ran COMMIT, and it only took effect inside the transaction the app rolled back.
    public var undidCommit: Bool { mode == .rollback && statements.contains { $0.command == "COMMIT" } }

    /// A COPY wrote a file, which neither the ROLLBACK nor restoring the store deletes.
    public var wroteFile: Bool {
        statements.contains { $0.command.hasPrefix("COPY") && $0.sql.contains(/\bto\s+(e?'|\$|program\b)/.ignoresCase()) }
    }

    /// Only by running as written, in the copy, does the script show what it would show on a server.
    public var needsRealCommit: Bool { !unmetModes.isEmpty || !commitGaps.isEmpty }

    /// The copy is of the original store, and it lacks what the learner saved in theirs. The ON
    /// COMMIT DROP table is rightly missing.
    public func missesWhatExists(in run: ScriptRun) -> Bool {
        guard run.error == nil, let code = error?.code, !run.commitGaps.contains(.temporaryTable) else { return false }
        return ["42P01", "42703", "42704", "42883", "3F000"].contains(code)
    }

    /// The last result with columns: it's the one exercises compare.
    public var last: PGResult? { statements.last { $0.result?.hasRows == true }?.result }
}

extension AppLanguage {
    /// A time limit in seconds: 3500 ms is "3,5 s".
    public func seconds(ms: Int) -> String {
        (Double(ms) / 1000).formatted(.number.precision(.fractionLength(0...1)).locale(locale)) + " s"
    }
}

func nowMs() -> Double { Double(DispatchTime.now().uptimeNanoseconds) / 1_000_000 }

public enum ScriptRunner {
    public static let displayLimit = 500

    /// The time limit of each command in a guide example: an endless recursion doesn't tie up the
    /// database. An example that touches its own `statement_timeout` runs with the server's default
    /// value, which it shows.
    public static func exampleTimeout(_ sql: String) -> Int? {
        sql.localizedCaseInsensitiveContains("statement_timeout") ? nil : 60_000
    }

    /// Runs a script inside BEGIN … ROLLBACK (or COMMIT), command by command. If the script
    /// controls its own transaction or has commands that don't run in one (VACUUM, CREATE INDEX
    /// CONCURRENTLY), it runs as is. `setup` prepares the scenario first, without going into the
    /// result. With `nestsTx`, BEGIN, COMMIT and ROLLBACK take effect inside the app's transaction
    /// (`NestedTransaction`), and only a command that doesn't run in one makes the script run as
    /// is. With `alwaysUndo` not even that: nothing is saved, and a VACUUM fails with PostgreSQL's
    /// own error. `keepsLocals` is the grader's, which checks the answer as if still inside its
    /// transaction.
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

    /// The number the next transaction that writes will get.
    private static func nextTransaction(_ c: PGConnection) -> String? {
        (try? c.execNow("SELECT pg_snapshot_xmax(pg_current_snapshot())"))?.result.rows.first?.first ?? nil
    }

    /// Whether any transaction that wrote, from `first` on, ended in COMMIT.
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
            // ROLLBACK undoes neither a PREPARE nor a session advisory lock: running again would
            // give 42P05. Outside a transaction, not even a SET.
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

    /// Whether there is an open transaction with something to lose. One that only read, or one an
    /// AND CHAIN just opened, has nothing.
    private static func leavesWork(_ c: PGConnection, _ statements: [StatementRun]) -> Bool {
        guard c.isInTransaction else { return false }
        if c.isInFailedTransaction {
            // In it the server doesn't answer anything anymore: the tags of what ran after the last
            // BEGIN count.
            return statements.reversed().prefix { !SQLText.isTxControl($0.sql) }
                .contains { $0.error == nil && $0.command.contains(/^(INSERT|UPDATE|DELETE|MERGE|COPY|CREATE|ALTER|DROP|TRUNCATE)\b/) }
        }
        return (try? c.execNow("SELECT pg_catalog.pg_current_xact_id_if_assigned() IS NOT NULL"))?.result.rows == [["t"]]
    }

    /// Runs a script without saving anything and, if it ends in a query or a write, measures its
    /// plan with EXPLAIN ANALYZE. The command is undone before measuring: a DELETE measured after
    /// running would no longer find the rows. It's the exercises' "Experimentar" and the query
    /// editor.
    public static func tryRun(_ c: PGConnection, _ sql: String, searchPath: String = "public", prep: String = "", setup: String = "",
                              explain: Bool = true, analyzeOptions: String = "ANALYZE, BUFFERS", limit: Int = displayLimit,
                              timeoutMs: Int? = nil, language: AppLanguage = .en) throws -> ScriptRun {
        var stmts = SQLText.split(sql)
        let candidate = explain ? SQLText.explainTarget(stmts) : nil
        // A COMMIT or ROLLBACK after the measured command would release the measurement savepoint.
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

    /// Runs each command of a setup script; the first error stops it.
    public static func execScript(_ c: PGConnection, _ sql: String) throws {
        for s in SQLText.split(sql) { try c.execNow(s.text) }
    }

    static func trimSemicolon(_ s: String) -> String {
        s.replacingOccurrences(of: #";\s*$"#, with: "", options: .regularExpression)
    }
}
