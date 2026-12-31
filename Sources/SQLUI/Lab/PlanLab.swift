import Foundation
import LearnCore
import LearnUI
import Observation
import SQLCore

/// The planner settings the plan screen lets you change. They apply only to the run (SET LOCAL).
struct PlannerSettings: Hashable, Sendable {
    var workMemKB = 4096
    var randomPageCost = 4.0
    var hashJoin = true
    var mergeJoin = true
    var nestLoop = true
    var seqScan = true
    var indexScan = true

    static let workMemSteps = [64, 128, 256, 512, 1024, 2048, 4096, 8192, 16384, 32768, 65536, 131072, 262144]

    static func memory(_ kb: Int, language: AppLanguage = .en) -> String {
        kb < 1024 ? "\(kb) kB" : "\(Numbers.integer(kb / 1024, language: language)) MB"
    }

    var toggles: [(name: String, value: Bool)] {
        [("enable_hashjoin", hashJoin), ("enable_mergejoin", mergeJoin), ("enable_nestloop", nestLoop),
         ("enable_seqscan", seqScan), ("enable_indexscan", indexScan)]
    }
}

/// An index on a table the plan reads. Those backing a PRIMARY KEY or UNIQUE only go away with the
/// constraint.
struct PlanIndex: Identifiable, Hashable, Sendable {
    let name: String
    let table: String
    /// "btree (created_at)"
    let definition: String
    let constraint: String?
    let primary: Bool

    var id: String { name }

    var dropSQL: String {
        if let constraint {
            return "ALTER TABLE public.\(Self.quote(table)) DROP CONSTRAINT \(Self.quote(constraint)) CASCADE;"
        }
        return "DROP INDEX public.\(Self.quote(name));"
    }

    static func quote(_ identifier: String) -> String {
        "\"" + identifier.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}

/// State of the "Execution plan" screen: the last measurement, the indexes of the plan's tables and
/// the planner controls. The query itself is saved in progress (`planQuery`).
@MainActor
@Observable
final class PlanLab {
    static let defaultQuery = """
        SELECT c.name, sum(i.quantity * i.unit_price) AS total
        FROM customers c
        JOIN orders p ON p.customer_id = c.id
        JOIN order_items i ON i.order_id = p.id
        WHERE p.created_at >= '2025-10-01'
        GROUP BY c.name
        ORDER BY total DESC
        LIMIT 10;
        """

    private(set) var run: ScriptRun?
    /// The text that produced `run`, to mark the error line only while it hasn't changed.
    private(set) var source: String?
    private(set) var running = false
    private(set) var ticket: QueryTicket?
    private(set) var indexes: [PlanIndex] = []
    var disabledIndexes: Set<String> = []
    var settings = PlannerSettings()
    private(set) var defaults = PlannerSettings()

    /// Indexes already seen, so the DROP of a disabled one still applies when the query changes.
    private var known: [String: PlanIndex] = [:]
    private var applied: Controls?
    private var appliedGeneration = -1
    private var defaultsGeneration = -1
    private var runID = 0

    struct Controls: Hashable {
        let settings: PlannerSettings
        let disabled: Set<String>
    }

    var controls: Controls { Controls(settings: settings, disabled: disabledIndexes) }

    var isDefault: Bool { settings == defaults && disabledIndexes.isEmpty }

    /// Needs measuring again: never measured, a control changed or the database was restored.
    func needsRun(generation: Int) -> Bool {
        run == nil || applied != controls || appliedGeneration != generation
    }

    /// What runs before the query, inside the same transaction that is rolled back at the end.
    var prep: String {
        var lines: [String] = []
        let drops = disabledIndexes.sorted().compactMap { known[$0]?.dropSQL }
        if !drops.isEmpty {
            lines.append("SET LOCAL lock_timeout = '3s';")
            lines += drops
        }
        if settings.workMemKB != defaults.workMemKB {
            lines.append("SET LOCAL work_mem = '\(settings.workMemKB)kB';")
        }
        if settings.randomPageCost != defaults.randomPageCost {
            lines.append("SET LOCAL random_page_cost = \(String(format: "%.1f", settings.randomPageCost));")
        }
        for (name, on) in settings.toggles where !on {
            lines.append("SET LOCAL \(name) = off;")
        }
        return lines.joined(separator: "\n")
    }

    func restoreDefaults() {
        settings = defaults
        disabledIndexes = []
    }

    func setIndex(_ index: PlanIndex, enabled: Bool) {
        if enabled { disabledIndexes.remove(index.name) } else { disabledIndexes.insert(index.name) }
    }

    /// Reads the server values once per database generation; "Restore defaults" uses them.
    func loadDefaults(db: DatabaseService) async {
        guard db.isReady, defaultsGeneration != db.generation else { return }
        defaultsGeneration = db.generation
        let names = ["work_mem", "random_page_cost"] + PlannerSettings().toggles.map(\.name)
        let list = names.map { "'\($0)'" }.joined(separator: ", ")
        guard let rows = try? await db.run({ c in
            try c.execNow("SELECT name, setting FROM pg_settings WHERE name IN (\(list))").result.rows
        }) else { return }
        var values: [String: String] = [:]
        for row in rows {
            if let name = row.first ?? nil, let value = row.last ?? nil { values[name] = value }
        }
        var loaded = PlannerSettings()
        loaded.workMemKB = values["work_mem"].flatMap(Int.init) ?? loaded.workMemKB
        loaded.randomPageCost = values["random_page_cost"].flatMap(Double.init) ?? loaded.randomPageCost
        loaded.hashJoin = values["enable_hashjoin"].map { $0 == "on" } ?? true
        loaded.mergeJoin = values["enable_mergejoin"].map { $0 == "on" } ?? true
        loaded.nestLoop = values["enable_nestloop"].map { $0 == "on" } ?? true
        loaded.seqScan = values["enable_seqscan"].map { $0 == "on" } ?? true
        loaded.indexScan = values["enable_indexscan"].map { $0 == "on" } ?? true
        if settings == defaults { settings = loaded }
        defaults = loaded
    }

    /// Measures the query with EXPLAIN (ANALYZE, BUFFERS) and, in the same database round trip,
    /// reads the indexes of the tables the plan touched.
    func execute(_ sql: String, db: DatabaseService, language: AppLanguage = .en) async {
        guard db.isReady else { return }
        runID += 1
        let id = runID
        let key = controls
        let generation = db.generation
        let prep = prep
        let keep = Set(disabledIndexes.compactMap { known[$0]?.table })
        running = true
        defer { if id == runID { running = false } }
        do {
            let ticket = QueryTicket()
            self.ticket = ticket
            let (run, found) = try await db.run(ticket) { c in
                let run = try ScriptRunner.tryRun(c, sql, prep: prep, explain: true, timeoutMs: 30_000, language: language)
                let tables = Set(run.plan?.root.flattened.compactMap(\.node.relation) ?? []).union(keep)
                let found = tables.isEmpty ? [] : try? PlanLab.fetchIndexes(c, tables: tables)
                return (run, found)
            }
            guard id == runID else { return }
            self.run = run
            if let found {
                found.forEach { known[$0.name] = $0 }
                if run.plan != nil || !keep.isEmpty { indexes = found }
            }
        } catch {
            guard id == runID else { return }
            var failed = ScriptRun()
            failed.internalError = (error as? PGError)?.message ?? error.localizedDescription
            run = failed
        }
        source = sql
        applied = key
        appliedGeneration = generation
    }

    nonisolated static func fetchIndexes(_ c: PGConnection, tables: Set<String>) throws -> [PlanIndex] {
        let names = tables.sorted().map { "'" + $0.replacingOccurrences(of: "'", with: "''") + "'" }.joined(separator: ", ")
        let sql = """
            SELECT t.relname, i.relname, pg_get_indexdef(i.oid), con.conname, x.indisprimary
            FROM pg_index x
            JOIN pg_class i ON i.oid = x.indexrelid
            JOIN pg_class t ON t.oid = x.indrelid
            JOIN pg_namespace n ON n.oid = t.relnamespace
            LEFT JOIN pg_constraint con ON con.conindid = i.oid AND con.conrelid = t.oid AND con.contype IN ('p', 'u', 'x')
            WHERE n.nspname = 'public' AND t.relname IN (\(names))
            ORDER BY t.relname, x.indisprimary DESC, i.relname
            """
        return try c.execNow(sql).result.rows.compactMap { row in
            guard row.count == 5, let table = row[0], let name = row[1] else { return nil }
            let def = row[2] ?? ""
            let using = def.range(of: " USING ").map { String(def[$0.upperBound...]) } ?? def
            return PlanIndex(name: name, table: table, definition: using, constraint: row[3], primary: row[4] == "t")
        }
    }
}
