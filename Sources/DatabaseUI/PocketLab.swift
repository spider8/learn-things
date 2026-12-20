import AppKit
import DatabaseCore
import Foundation
import LearnCore
import Observation
import PieceCore
import PieceUI
import UniformTypeIdentifiers

/// O laboratório Banco de bolso: um banco no formato do SQLite que recebe comandos, com o mapa das
/// páginas, a árvore e os bytes do arquivo depois de cada um, e o rastro do que o comando fez.
@MainActor
@Observable
final class PocketLab {
    struct Entry: Identifiable, Hashable {
        let id: Int
        let sql: String
        let outcome: PocketOutcome
        /// O comando rodou com as peças do aluno.
        let mine: Bool
    }

    enum View: String, Hashable {
        case map, tree
    }

    enum Check: Hashable {
        case running
        case done(SQLiteCheck.Report, ours: [String: Int])
        case failed(String)
    }

    let engine: PocketEngine
    private let progress: PieceProgressStore
    private(set) var language: AppLanguage
    weak var course: CourseModel?

    private(set) var history: [Entry] = []
    private(set) var overview = FileOverview.empty
    private(set) var running = false
    private(set) var opened = false
    /// O motor não abriu: defeito do app, e não do aluno.
    private(set) var failure: String?
    /// Uma peça do aluno não carregou, e o laboratório seguiu com a referência.
    private(set) var refused: CompileError?
    var input = ""
    var view = View.map
    var selectedPage: Int? {
        didSet { if selectedPage != oldValue { Task { await loadPage() } } }
    }
    private(set) var pageDetail: PageDetail?
    /// A tabela ou o índice cuja árvore está à mostra.
    var treeRoot: String? {
        didSet { if treeRoot != oldValue { Task { await loadTree() } } }
    }
    private(set) var tree: TreeNode?
    /// O passo do rastro do último comando que o mapa ilumina; nil mostra o comando inteiro.
    var step: Int? {
        didSet { if step != oldValue { Task { await loadStepPage() } } }
    }
    /// A página do passo à mostra, para a figura do mapa quando nenhuma foi escolhida.
    private(set) var stepPage: PageDetail?
    private(set) var check: Check?

    private var nextID = 0
    private var launchStep: Int?

    init(engine: PocketEngine, progress: PieceProgressStore, language: AppLanguage, launch: LaunchOptions) {
        self.engine = engine
        self.progress = progress
        self.language = language
        launchStep = launch.step
        launchView = launch.view
        if let scenario = launch.scenario, scenario == "demo" { demo = true }
    }

    private var demo = false
    /// `-view tree` abre a árvore da tabela; `-view sqlite` já confere o arquivo com o sqlite3.
    private var launchView: String?

    func t(_ en: String, _ pt: String) -> String { language.t(en, pt) }

    /// Com as peças do aluno que passaram em tudo no lugar das de referência. Trocar reabre o banco
    /// com o mesmo arquivo.
    var myPieces: Bool {
        get { progress.extra("myPieces")?.bool ?? false }
        set {
            guard newValue != myPieces else { return }
            progress.setExtra("myPieces", .bool(newValue))
            Task { await reopen() }
        }
    }

    var minePieces: [MinePiece] { myPieces ? (course?.minePieces ?? []) : [] }

    var lastEvents: [TraceEvent] {
        guard case .result(let result)? = history.last?.outcome else { return [] }
        return result.events
    }

    /// As páginas que o rastro alcançou até o passo escolhido, e a do passo em si.
    var touched: (all: Set<Int>, current: Int?) {
        let events = lastEvents
        guard !events.isEmpty else { return ([], nil) }
        let upTo = min(step ?? events.count - 1, events.count - 1)
        var all = Set<Int>()
        for event in events[...upTo] {
            if let page = event.page { all.insert(page) }
            all.formUnion(event.into ?? [])
        }
        return (all, events[upTo].page)
    }

    // MARK: Abrir e fechar

    func loadIfNeeded() async {
        guard !opened else { return }
        await open(bytes: nil)
        if demo {
            demo = false
            for sql in Self.demoScript(language) { await run(sql) }
            if let launchStep { step = launchStep }
        }
        let requested = launchView
        launchView = nil
        switch requested {
        case "tree":
            treeRoot = overview.schema.first { !$0.isIndex }?.name ?? treeRoot
            view = .tree
        case "sqlite": await checkWithSQLite()
        default: break
        }
    }

    private func open(bytes: Data?) async {
        running = true
        defer { running = false }
        refused = nil
        failure = nil
        switch await engine.open(bytes: bytes, mine: minePieces, language: language) {
        case .opened: break
        case .compileFailed(let error): refused = error
        case .failed(let message): failure = message
        }
        opened = failure == nil
        await refresh()
    }

    private func reopen() async {
        guard opened else { return }
        let bytes = await engine.bytes()
        await open(bytes: bytes)
    }

    /// Um banco vazio, com as mesmas peças.
    func newDatabase() async {
        history.removeAll()
        step = nil
        check = nil
        selectedPage = nil
        treeRoot = nil
        await open(bytes: nil)
    }

    func reload(language next: AppLanguage) {
        language = next
        Task { await reopen() }
    }

    // MARK: Comandos

    func run(_ sql: String? = nil) async {
        let text = (sql ?? input).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !running else { return }
        if !opened { await open(bytes: nil) }
        running = true
        let outcome = await engine.exec(text, language: language)
        running = false
        history.append(Entry(id: nextID, sql: text, outcome: outcome, mine: myPieces && refused == nil))
        nextID += 1
        if sql == nil { input = "" }
        step = nil
        check = nil
        await refresh()
        // A árvore à mostra passa a ser a da tabela ou do índice que acabou de nascer.
        if case .result(let result) = outcome, result.ok, text.uppercased().hasPrefix("CREATE") {
            treeRoot = overview.schema.last?.name ?? treeRoot
        }
    }

    private func refresh() async {
        overview = await engine.overview() ?? .empty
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

    // MARK: SQLite e exportar

    func checkWithSQLite() async {
        guard let bytes = await engine.bytes() else { return }
        check = .running
        let tables = overview.schema.filter { !$0.isIndex }.map(\.name)
        let ours = await engine.counts()
        switch await SQLiteCheck.run(bytes: bytes, tables: tables) {
        case .success(let report): check = .done(report, ours: ours)
        case .failure(.missingTool): check = .failed(t("/usr/bin/sqlite3 was not found on this Mac.", "O /usr/bin/sqlite3 não foi encontrado neste Mac."))
        case .failure(.failed(let message)): check = .failed(message)
        }
    }

    func export() async {
        guard let bytes = await engine.bytes() else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = t("pocket.db", "bolso.db")
        panel.allowedContentTypes = [UTType(filenameExtension: "db") ?? .data]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try bytes.write(to: url)
        } catch {
            check = .failed(t("Could not save: \(error.localizedDescription)", "Não deu para salvar: \(error.localizedDescription)"))
        }
    }

    /// Os comandos que aparecem como sugestão: do banco vazio ao índice.
    func suggestions() -> [String] {
        let tables = overview.schema.filter { !$0.isIndex }
        guard let table = tables.first else {
            return [t("CREATE TABLE customer (id INTEGER PRIMARY KEY, name TEXT, balance REAL)",
                      "CREATE TABLE cliente (id INTEGER PRIMARY KEY, nome TEXT, saldo REAL)")]
        }
        let name = table.name
        let text = Self.textColumn(table.sql)
        var out = [".fill \(name) 300", "SELECT * FROM \(name) WHERE id = 42"]
        if let text {
            if !overview.schema.contains(where: { $0.isIndex && $0.table == name }) {
                out.append("CREATE INDEX \(name)_\(text) ON \(name)(\(text))")
            }
            out.append("SELECT id, \(text) FROM \(name) WHERE \(text) = 'ana 7'")
        }
        out.append("DELETE FROM \(name) WHERE id < 150")
        return out
    }

    /// A primeira coluna TEXT de um CREATE TABLE.
    static func textColumn(_ sql: String) -> String? {
        guard let open = sql.firstIndex(of: "("), let close = sql.lastIndex(of: ")") else { return nil }
        for column in sql[sql.index(after: open)..<close].split(separator: ",") {
            let words = column.split(separator: " ")
            if words.count >= 2, words[1].uppercased() == "TEXT" { return String(words[0]) }
        }
        return nil
    }

    /// `-scenario demo`: o laboratório já aberto com uma tabela, um índice e algumas consultas,
    /// para conferir a tela.
    static func demoScript(_ language: AppLanguage) -> [String] {
        if language == .pt {
            return [
                "CREATE TABLE cliente (id INTEGER PRIMARY KEY, nome TEXT, saldo REAL)",
                ".fill cliente 400",
                "CREATE INDEX cliente_nome ON cliente(nome)",
                "SELECT * FROM cliente WHERE id = 42",
                "INSERT INTO cliente VALUES (1000, 'nova cliente', 10.5)",
            ]
        }
        return [
            "CREATE TABLE customer (id INTEGER PRIMARY KEY, name TEXT, balance REAL)",
            ".fill customer 400",
            "CREATE INDEX customer_name ON customer(name)",
            "SELECT * FROM customer WHERE id = 42",
            "INSERT INTO customer VALUES (1000, 'new customer', 10.5)",
        ]
    }
}
