import AppKit
import DatabaseCore
import Foundation
import LearnCore
import Observation
import PieceCore
import PieceUI
import UniformTypeIdentifiers

/// The pocket database lab: a database in the SQLite format that takes commands, with the page map,
/// the tree and the file's bytes after each one, and the trace of what the command did.
@MainActor
@Observable
final class PocketLab {
    struct Entry: Identifiable, Hashable {
        let id: Int
        let sql: String
        let outcome: PocketOutcome
        /// The command ran with the learner's pieces.
        let mine: Bool
        let connection: String
        /// The language the command ran in.
        let language: AppLanguage

        /// `text`, what the command answered, in the current language.
        func words(_ text: String, in lang: AppLanguage) -> String {
            guard lang != language, case .result(let result) = outcome, let translated = result.translated else { return text }
            return translated
        }

        var ranInWAL: Bool {
            if case .result(let result) = outcome { return result.mode == .wal }
            return false
        }
    }

    enum View: String, Hashable {
        case map, tree, wal
    }

    enum Check: Hashable {
        case running
        case done(SQLiteCheck.Report, ours: Ours)
        case failed(String)
    }

    /// The pocket database's side of a check: the counts and, if there was one, the last query.
    struct Ours: Hashable {
        let counts: [String: Int]
        let query: String?
        let rows: [[JSONValue]]
        let total: Int
        let ordered: Bool
        /// Some connection was in the middle of a transaction: SQLite only sees what has been committed.
        let transactionOpen: Bool
    }

    let engine: PocketEngine
    private let progress: PieceProgressStore
    private(set) var language: AppLanguage
    weak var course: CourseModel?

    private(set) var history: [Entry] = []
    private(set) var overview = FileOverview.empty
    private(set) var running = false
    /// Since when the command that has already passed one second has been running. The others end
    /// before there is time to read how long they took.
    private(set) var slowSince: Date?
    @ObservationIgnored private var stopSignal: StopSignal?
    private(set) var opened = false
    /// The engine didn't open: a bug in the app, not the learner's.
    private(set) var failure: String?
    /// One of the learner's pieces didn't load, and the lab went on with the reference one.
    private(set) var refused: CompileError?
    var input = ""
    var view = View.map
    var selectedPage: Int? {
        didSet { if selectedPage != oldValue { Task { await loadPage() } } }
    }
    private(set) var pageDetail: PageDetail?
    /// The table or index whose tree is on view.
    var treeRoot: String? {
        didSet { if treeRoot != oldValue { Task { await loadTree() } } }
    }
    private(set) var tree: TreeNode?
    /// The step of the last command's trace that the map lights up; nil shows the whole command.
    var step: Int? {
        didSet { if step != oldValue { Task { await loadStepPage() } } }
    }
    /// The page of the step on view, for the map figure when none has been chosen.
    private(set) var stepPage: PageDetail?
    private(set) var check: Check?
    /// The connection that runs the next command: B only exists in WAL mode.
    var connection = "A"
    /// The -wal file frame by frame, for the log view.
    private(set) var wal = WalOverview.empty
    /// Changes each time the engine reopens: Power failure and Challenges redo what they had.
    private(set) var generation = 0

    private var nextID = 0
    private var launchStep: Int?
    /// Where the database is kept between one session and another; nil in the tests and in the checks.
    @ObservationIgnored private let storage: URL?
    /// The learner's pieces the engine opened with. Solving or changing a piece doesn't reopen the
    /// engine: the next lab screen compares and reopens the same file with the current pieces.
    private var openedWith: [MinePiece] = []

    init(engine: PocketEngine, progress: PieceProgressStore, language: AppLanguage, launch: LaunchOptions, storage: URL? = nil) {
        self.engine = engine
        self.storage = storage
        self.progress = progress
        self.language = language
        launchStep = launch.step
        launchView = launch.view
        demo = launch.scenario
    }

    /// `-scenario demo`, `wal` or `alter`: the script that runs on opening.
    private var demo: String?
    /// `-view tree` opens the table's tree; `-view wal`, the log; `-view sqlite` checks the file
    /// with sqlite3 right away.
    private var launchView: String?

    func t(_ en: String, _ pt: String) -> String { language.t(en, pt) }

    /// With the learner's pieces that passed everything in place of the reference ones. Switching
    /// reopens the database with the same file.
    var myPieces: Bool {
        get { progress.extra("myPieces")?.bool ?? false }
        set {
            guard newValue != myPieces else { return }
            progress.setExtra("myPieces", .bool(newValue))
            Task { await reopen() }
        }
    }

    var minePieces: [MinePiece] { myPieces ? (course?.minePieces ?? []) : [] }

    var lastResult: CommandResult? {
        guard case .result(let result)? = history.last?.outcome else { return nil }
        return result
    }

    var lastEvents: [TraceEvent] { lastResult?.events ?? [] }

    /// The pages the trace reached up to the chosen step, and that of the step itself.
    var touched: (all: Set<Int>, current: Int?) {
        let events = lastEvents
        guard !events.isEmpty else { return ([], nil) }
        guard let step else { return (Set(lastResult?.touched ?? []), events.last?.page) }
        let upTo = min(step, events.count - 1)
        var all = Set<Int>()
        for event in events[...upTo] {
            if let page = event.page { all.insert(page) }
            all.formUnion(event.into ?? [])
        }
        return (all, events[upTo].page)
    }

    // MARK: Open and close

    func loadIfNeeded() async {
        guard !opened else { return await refreshPieces() }
        await open(storage.flatMap(PocketFile.init(contentsOf:)))
        if let script = demo.flatMap({ Self.demoScript($0, language) }) {
            demo = nil
            for (sql, name) in script {
                connection = name
                await run(sql)
            }
            if let launchStep { step = launchStep }
        }
        let requested = launchView
        launchView = nil
        switch requested {
        case "tree":
            treeRoot = overview.schema.first { !$0.isIndex }?.name ?? treeRoot
            view = .tree
        case "wal" where overview.isWAL: view = .wal
        case "sqlite": await checkWithSQLite()
        default: break
        }
    }

    private func open(_ file: PocketFile?) async {
        running = true
        defer { running = false }
        refused = nil
        failure = nil
        let mine = minePieces
        openedWith = mine
        switch await engine.open(bytes: file?.database, wal: file?.wal, mine: mine, language: language) {
        case .opened: break
        case .compileFailed(let error): refused = error
        case .failed(let message): failure = message
        }
        opened = failure == nil
        generation += 1
        connection = "A"
        await refresh()
    }

    /// Reopens the same file if the learner's pieces changed since the engine opened. Closed, it
    /// does nothing: the lab's first screen opens with the current ones.
    func refreshPieces() async {
        let mine = minePieces
        guard opened, mine != openedWith else { return }
        // Marks before waiting: the screen calls twice on opening, and only one reopens.
        openedWith = mine
        await reopen()
    }

    func reopen() async {
        guard opened else { return }
        await open(await engine.file())
    }

    /// Saves the database as it was left after a command that wrote.
    private func save() async {
        guard let storage, let file = await engine.file() else { return }
        do {
            try await Task.detached { try file.write(to: storage) }.value
        } catch {
            failure = t("The database was not kept for next time: \(error.localizedDescription)",
                        "O banco não ficou guardado para a próxima vez: \(error.localizedDescription)")
        }
    }

    /// There is some table in the file: starting another one erases data.
    var hasData: Bool { !overview.schema.isEmpty }

    /// An empty database, with the same pieces. What was stored goes away.
    func newDatabase() async {
        history.removeAll()
        step = nil
        check = nil
        selectedPage = nil
        treeRoot = nil
        // The old file doesn't stay on screen while the new one opens.
        overview = .empty
        wal = .empty
        tree = nil
        if view == .wal { view = .map }
        await open(nil)
        await save()
    }

    func reload(language next: AppLanguage) {
        language = next
        if case .failed = check { check = nil }
        // The learner's pieces are in one language, and only they ask for another open: it undoes
        // the open transaction.
        Task { if refused == nil, failure == nil { await refreshPieces() } else { await reopen() } }
    }

    // MARK: Commands

    func run(_ sql: String? = nil) async {
        let text = (sql ?? input).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !running else { return }
        if !opened { await loadIfNeeded() }
        running = true
        let start = Date.now, signal = StopSignal()
        stopSignal = signal
        let clock = Task {
            try await Task.sleep(for: .seconds(1))
            // The command may have finished between the end of the wait and the return here.
            if stopSignal === signal { slowSince = start }
        }
        let outcome = await engine.exec(text, connection: connection, language: language, stop: signal)
        clock.cancel()
        stopSignal = nil
        slowSince = nil
        if case .result(let result) = outcome, result.writes > 0 { await save() }
        running = false
        history.append(Entry(id: nextID, sql: text, outcome: outcome, mine: myPieces && refused == nil, connection: connection, language: language))
        nextID += 1
        if sql == nil { input = "" }
        step = nil
        check = nil
        await refresh()
        // The tree on view becomes that of the table or index that was just created.
        if case .result(let result) = outcome, result.ok, text.uppercased().hasPrefix("CREATE") {
            treeRoot = overview.schema.last?.name ?? treeRoot
        }
    }

    /// Stops the running command. The file goes back to what it was before it.
    func stop() { stopSignal?.set() }

    /// Two connections add to the same balance: the second one read before the first one's commit
    /// and is rejected.
    func playLostUpdate() async {
        if !opened { await loadIfNeeded() }
        for (sql, name) in Self.lostUpdateScript(existing: overview.schema.map(\.name)) {
            connection = name
            await run(sql)
            if history.last?.outcome == .stopped { return }
        }
    }

    private func refresh() async {
        overview = await engine.overview() ?? .empty
        wal = await engine.wal() ?? .empty
        if !overview.isWAL {
            connection = "A"
            if view == .wal { view = .map }
        }
        if treeRoot == nil || !overview.schema.contains(where: { $0.name == treeRoot }) {
            treeRoot = overview.schema.first { !$0.isIndex }?.name ?? overview.schema.first?.name
        }
        if let page = selectedPage, page > overview.pageCount { selectedPage = nil }
        await loadPage()
        await loadStepPage()
        await loadTree()
    }

    private func loadStepPage() async {
        guard let n = touched.current else {
            stepPage = nil
            return
        }
        stepPage = await engine.page(n)
    }

    private func loadPage() async {
        guard let n = selectedPage else {
            pageDetail = nil
            return
        }
        pageDetail = await engine.page(n)
    }

    private func loadTree() async {
        guard let name = treeRoot, let entry = overview.schema.first(where: { $0.name == name }) else {
            tree = nil
            return
        }
        tree = await engine.tree(entry.root)
    }

    // MARK: SQLite and export

    /// The last query that succeeded, to run again in SQLite. A command that succeeded after it (an
    /// INSERT, an ALTER TABLE) changed what it would read, and then there is nothing to compare.
    private var lastQuery: (sql: String, result: CommandResult)? {
        for entry in history.reversed() {
            guard case .result(let result) = entry.outcome, result.ok else { continue }
            let upper = entry.sql.uppercased()
            if upper.hasPrefix("EXPLAIN") { continue }
            guard upper.hasPrefix("SELECT") else { return nil }
            guard result.columns?.isEmpty == false, result.rows != nil else { continue }
            return (entry.sql, result)
        }
        return nil
    }

    func checkWithSQLite() async {
        guard let bytes = await engine.bytes() else { return }
        check = .running
        let walData = await engine.walBytes()
        let tables = overview.schema.filter { !$0.isIndex }.map(\.name)
        let query = lastQuery
        let ours = Ours(counts: await engine.counts(), query: query?.sql, rows: query?.result.rows ?? [],
                        total: query?.result.total ?? 0,
                        ordered: query.map { $0.sql.uppercased().contains("ORDER BY") } ?? false,
                        transactionOpen: overview.transactionOpen)
        switch await SQLiteCheck.run(bytes: bytes, wal: walData, tables: tables, query: query?.sql) {
        case .success(let report): check = .done(report, ours: ours)
        case .failure(.missingTool): check = .failed(t("/usr/bin/sqlite3 was not found on this Mac.", "O /usr/bin/sqlite3 não foi encontrado neste Mac."))
        case .failure(.failed(let message)): check = .failed(message)
        }
    }

    /// Writes the file and, in WAL mode with frames, the -wal beside it, with the same name and
    /// `-wal` at the end: that's how sqlite3 finds it.
    func export() async {
        guard let bytes = await engine.bytes() else { return }
        let walData = await engine.walBytes()
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "pocket.db"
        panel.allowedContentTypes = [UTType(filenameExtension: "db") ?? .data]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try bytes.write(to: url)
            let walURL = URL(fileURLWithPath: url.path + "-wal")
            if let walData {
                try walData.write(to: walURL)
            } else if FileManager.default.fileExists(atPath: walURL.path) {
                // An old -wal beside it would make sqlite3 read pages that aren't from this file.
                try FileManager.default.removeItem(at: walURL)
            }
        } catch {
            check = .failed(t("Could not save: \(error.localizedDescription)", "Não deu para salvar: \(error.localizedDescription)"))
        }
    }

    /// The commands that show up as suggestions: from the empty database to the index, the plan and the log.
    func suggestions() -> [String] {
        let tables = overview.schema.filter { !$0.isIndex }
        guard let table = tables.first else {
            return ["CREATE TABLE customer (id INTEGER PRIMARY KEY, name TEXT, balance REAL)"]
        }
        let name = table.name
        let text = Self.textColumn(table.sql)
        if overview.isWAL {
            let open = connection == "A" ? overview.openA == true : overview.openB == true
            return [open ? "COMMIT" : "BEGIN", ".fill \(name) 20", "SELECT count(*) FROM \(name)", "PRAGMA wal_checkpoint"]
        }
        var out = [".fill \(name) 300", "SELECT * FROM \(name) WHERE id = 42"]
        if let text {
            if !overview.schema.contains(where: { $0.isIndex && $0.table == name }) {
                out.append("CREATE INDEX \(name)_\(text) ON \(name)(\(text))")
            }
            out.append("EXPLAIN QUERY PLAN SELECT id FROM \(name) WHERE \(text) = 'ana 7'")
        }
        if !table.sql.localizedCaseInsensitiveContains(" vip ") {
            out.append("ALTER TABLE \(name) ADD COLUMN vip INTEGER DEFAULT 0")
        }
        out.append("SELECT count(*) FROM \(name)")
        out.append("PRAGMA journal_mode = WAL")
        return out
    }

    /// The first TEXT column of a CREATE TABLE.
    static func textColumn(_ sql: String) -> String? {
        guard let open = sql.firstIndex(of: "("), let close = sql.lastIndex(of: ")") else { return nil }
        for column in sql[sql.index(after: open)..<close].split(separator: ",") {
            let words = column.split(separator: " ")
            if words.count >= 2, words[1].uppercased() == "TEXT" { return String(words[0]) }
        }
        return nil
    }

    static func lostUpdateScript(existing: [String]) -> [(String, String)] {
        let table = "sample_account"
        let read = "SELECT balance FROM \(table) WHERE id = 1"
        func write(_ value: Int) -> String { "UPDATE \(table) SET balance = \(value) WHERE id = 1" }
        return [
            ("PRAGMA journal_mode = WAL", "A"),
            (existing.contains(table) ? "DELETE FROM \(table)" : "CREATE TABLE \(table) (id INTEGER PRIMARY KEY, balance INTEGER)", "A"),
            ("INSERT INTO \(table) VALUES (1, 100)", "A"),
            ("BEGIN", "A"), (read, "A"),
            ("BEGIN", "B"), (read, "B"),
            (write(110), "A"), ("COMMIT", "A"),
            (write(120), "B"), ("ROLLBACK", "B"),
            ("BEGIN", "B"), (read, "B"), (write(130), "B"), ("COMMIT", "B"),
        ]
    }

    /// `-scenario demo`: the lab already open with a table, an index and some queries, to check the
    /// screen. `-scenario wal` goes on in WAL mode, with a transaction open on connection A and B
    /// reading the snapshot from before it. `-scenario types` shows affinity: a table without
    /// STRICT converting what it can, and a STRICT one rejecting the rest. `-scenario alter` adds a
    /// column with DEFAULT, inserts a row that has the value and renames a column: the old, shorter
    /// rows show up in the page's cells.
    static func demoScript(_ name: String, _ language: AppLanguage) -> [(String, String)]? {
        let base = [
            "CREATE TABLE customer (id INTEGER PRIMARY KEY, name TEXT, balance REAL)",
            ".fill customer 400",
            "CREATE INDEX customer_name ON customer(name)",
            "SELECT * FROM customer WHERE id = 42",
            "INSERT INTO customer VALUES (1000, '\(language.t("new customer", "nova cliente"))', 10.5)",
        ]
        switch name {
        case "demo": return base.map { ($0, "A") }
        case "wal":
            return base.map { ($0, "A") } + [
                ("PRAGMA journal_mode = WAL", "A"),
                (".fill customer 30", "A"),
                ("BEGIN", "A"),
                ("DELETE FROM customer WHERE id < 100", "A"),
                ("SELECT count(*) FROM customer", "B"),
            ]
        case "types":
            return [
                "CREATE TABLE reading (id INTEGER PRIMARY KEY, at INTEGER, temp REAL, label VARCHAR(20), raw)",
                "INSERT INTO reading VALUES (1, '12', 21, 7, '7'), (2, 'noon', 'n/a', 7.5, 7), (' 3 ', '1e3', '-2.5', 0.1, NULL)",
                "CREATE TABLE tight (id INTEGER PRIMARY KEY, n INTEGER, r REAL) STRICT",
                "INSERT INTO tight VALUES (1, '42', 3)",
                "INSERT INTO tight VALUES (2, 'x', 1)",
                "SELECT * FROM reading WHERE at = '12' OR label = 7.5",
                "SELECT * FROM reading",
            ].map { ($0, "A") }
        case "alter":
            return (base + [
                "ALTER TABLE customer ADD COLUMN vip INTEGER DEFAULT 0",
                "INSERT INTO customer VALUES (1001, '\(language.t("vip customer", "cliente vip"))', 99.5, 1)",
                "ALTER TABLE customer RENAME COLUMN balance TO credit",
                "SELECT * FROM customer WHERE id >= 400",
            ]).map { ($0, "A") }
        default: return nil
        }
    }
}
