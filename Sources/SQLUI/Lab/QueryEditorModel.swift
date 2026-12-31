import Foundation
import LearnCore
import LearnUI
import Observation
import SQLCore

/// One editor run, for the side panel's history.
struct QueryHistoryEntry: Identifiable, Hashable {
    let id = UUID()
    let sql: String
    let date: Date
    let ok: Bool
    /// "SELECT 10", "UPDATE 3 · COMMIT", "42P01"…
    let summary: String
    let explained: Bool

    var firstLine: String {
        let lines = sql.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
        return lines.first { !$0.isEmpty && !$0.hasPrefix("--") } ?? lines.first ?? ""
    }
}

/// A table in the editor panel.
struct EditorTable: Identifiable, Sendable {
    struct Column: Sendable {
        let name: String
        let type: String
        let key: String
    }

    let name: String
    let rows: Int
    let columns: [Column]
    var id: String { name }
}

/// State of the query editor, shared by the screen and the side panel. The text is saved in
/// progress (`editor`).
@MainActor
@Observable
final class QueryEditorModel {
    /// The SQL is the same in both languages; only the comment changes.
    static func defaultText(for language: AppLanguage) -> String {
        language.t(
            "-- This editor runs against the store database.\n-- Press ⌘↩ to run; \"Explain\" measures the query plan.\n",
            "-- O editor roda no banco store.\n-- ⌘↩ executa; \"Explicar\" mede o plano da última consulta.\n"
        ) + """
            SELECT p.name, p.price, c.name AS category
            FROM products p
            JOIN categories c ON c.id = p.category_id
            ORDER BY p.price DESC
            LIMIT 10;
            """
    }

    enum Output: Hashable { case result, plan }

    static let historyLimit = 15

    private var language: AppLanguage
    var mode: RunMode = .rollback
    var output: Output = .result
    private(set) var run: ScriptRun?
    /// The text that produced `run`: the error line stays marked only while it doesn't change.
    private(set) var source: String?
    /// Failure before reaching the database (PostgreSQL down, connection lost).
    private(set) var failure: PGError?
    private(set) var running = false
    private(set) var ticket: QueryTicket?
    private(set) var history: [QueryHistoryEntry] = []
    /// The database tables as they are now; nil until the first read.
    private(set) var tables: [EditorTable]?
    /// How many runs may have written to the database: the panel reads the tables again on each one.
    private(set) var writes = 0
    private var runID = 0

    init(language: AppLanguage = .en) {
        self.language = language
    }

    /// Result and history stay: they come from the same database in both languages.
    func setLanguage(_ newLanguage: AppLanguage) {
        language = newLanguage
    }

    /// Runs the whole script, rolled back at the end or saved with COMMIT, depending on `mode`.
    /// When rolling back, a COMMIT in the text doesn't save.
    func execute(_ sql: String, db: DatabaseService) async {
        let mode = mode
        await perform(sql, db: db, explained: false) { c in
            try ScriptRunner.run(c, sql, mode: mode, alwaysUndo: mode == .rollback)
        }
        if mode != .rollback { writes += 1 }
    }

    func loadTables(_ db: DatabaseService) async {
        guard db.isReady, let found = try? await db.run({ c in
            try SchemaCatalog.tables(c, schema: "public").map { table in
                let columns = try SchemaCatalog.detail(c, schema: "public", table: table.name).columns
                return EditorTable(name: table.name, rows: table.rows, columns: columns.map { .init(name: $0.name, type: $0.type, key: $0.key) })
            }
        }) else { return }
        tables = found
    }

    /// Runs without saving anything and measures the plan of the script's last query.
    func explain(_ sql: String, db: DatabaseService) async {
        let lang = language
        await perform(sql, db: db, explained: true) { c in
            try ScriptRunner.tryRun(c, sql, explain: true, language: lang)
        }
    }

    /// The database was restored: the result on screen came from something that no longer exists.
    func clearOutput() {
        run = nil
        source = nil
        failure = nil
        output = .result
    }

    func clearHistory() {
        history = []
    }

    private func perform(_ sql: String, db: DatabaseService, explained: Bool,
                         _ body: @escaping @Sendable (PGConnection) throws -> ScriptRun) async {
        guard db.isReady else { return }
        runID += 1
        let id = runID
        running = true
        defer { if id == runID { running = false } }
        do {
            let ticket = QueryTicket()
            self.ticket = ticket
            let result = try await db.run(ticket, in: .editor, body)
            guard id == runID else { return }
            run = result
            failure = nil
            output = explained && result.plan != nil ? .plan : .result
            remember(sql, result, explained: explained)
        } catch {
            guard id == runID else { return }
            run = nil
            failure = error as? PGError ?? PGError(message: error.localizedDescription)
        }
        source = sql
    }

    private func remember(_ sql: String, _ run: ScriptRun, explained: Bool) {
        guard !run.statements.isEmpty else { return }
        let lang = language
        let summary: String
        if let e = run.error {
            summary = e.interrupted ? lang.t("stopped", "interrompida") : e.code ?? lang.t("error", "erro")
        } else {
            let commands = run.statements.map(\.command).filter { !$0.isEmpty }
            var text = commands.count > 2
                ? lang.t("\(commands.count) statements", "\(commands.count) comandos")
                : commands.joined(separator: " · ")
            if run.mode == .commit { text += " · COMMIT" }
            summary = text.isEmpty ? lang.t("no statements", "sem comandos") : text
        }
        history.removeAll { $0.sql == sql }
        history.insert(QueryHistoryEntry(sql: sql, date: .now, ok: run.error == nil, summary: summary, explained: explained), at: 0)
        if history.count > Self.historyLimit { history.removeLast(history.count - Self.historyLimit) }
    }
}
