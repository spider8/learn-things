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
        let connection: String
        /// O idioma em que o comando rodou.
        let language: AppLanguage

        /// `text`, o que o comando respondeu, no idioma de agora.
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

    /// O lado do banco de bolso numa conferência: as contagens e, se houve, a última consulta.
    struct Ours: Hashable {
        let counts: [String: Int]
        let query: String?
        let rows: [[JSONValue]]
        let total: Int
        let ordered: Bool
        /// Alguma conexão estava no meio de uma transação: o SQLite só vê o que foi confirmado.
        let transactionOpen: Bool
    }

    let engine: PocketEngine
    private let progress: PieceProgressStore
    private(set) var language: AppLanguage
    weak var course: CourseModel?

    private(set) var history: [Entry] = []
    private(set) var overview = FileOverview.empty
    private(set) var running = false
    /// Desde quando roda o comando que já passou de um segundo. Os outros acabam antes de dar para
    /// ler quanto tempo levaram.
    private(set) var slowSince: Date?
    @ObservationIgnored private var stopSignal: StopSignal?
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
    /// A conexão que roda o próximo comando: a B só existe no modo WAL.
    var connection = "A"
    /// O arquivo -wal quadro a quadro, para a vista do log.
    private(set) var wal = WalOverview.empty
    /// Muda a cada vez que o motor reabre: a Queda de energia e os Desafios refazem o que tinham.
    private(set) var generation = 0

    private var nextID = 0
    private var launchStep: Int?
    /// Onde o banco fica guardado entre uma sessão e outra; nil nos testes e nas conferências.
    @ObservationIgnored private let storage: URL?
    /// As peças do aluno com que o motor abriu. Resolver ou mudar uma peça não reabre o motor: a
    /// próxima tela do laboratório compara e reabre o mesmo arquivo com as peças de agora.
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

    /// `-scenario demo`, `wal` ou `alter`: o roteiro que roda ao abrir.
    private var demo: String?
    /// `-view tree` abre a árvore da tabela; `-view wal`, o log; `-view sqlite` já confere o arquivo
    /// com o sqlite3.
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

    var lastResult: CommandResult? {
        guard case .result(let result)? = history.last?.outcome else { return nil }
        return result
    }

    var lastEvents: [TraceEvent] { lastResult?.events ?? [] }

    /// As páginas que o rastro alcançou até o passo escolhido, e a do passo em si.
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

    // MARK: Abrir e fechar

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

    /// Reabre o mesmo arquivo se as peças do aluno mudaram desde que o motor abriu. Fechado, não
    /// faz nada: a primeira tela do laboratório abre com as de agora.
    func refreshPieces() async {
        let mine = minePieces
        guard opened, mine != openedWith else { return }
        // Marca antes de esperar: a tela chama duas vezes ao abrir, e só uma reabre.
        openedWith = mine
        await reopen()
    }

    func reopen() async {
        guard opened else { return }
        await open(await engine.file())
    }

    /// Guarda o banco como ficou depois de um comando que gravou.
    private func save() async {
        guard let storage, let file = await engine.file() else { return }
        do {
            try await Task.detached { try file.write(to: storage) }.value
        } catch {
            failure = t("The database was not kept for next time: \(error.localizedDescription)",
                        "O banco não ficou guardado para a próxima vez: \(error.localizedDescription)")
        }
    }

    /// Há alguma tabela no arquivo: começar outro apaga dados.
    var hasData: Bool { !overview.schema.isEmpty }

    /// Um banco vazio, com as mesmas peças. O que estava guardado vai embora.
    func newDatabase() async {
        history.removeAll()
        step = nil
        check = nil
        selectedPage = nil
        treeRoot = nil
        // O arquivo antigo não fica na tela enquanto o novo abre.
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
        // As peças do aluno são de um idioma, e só elas pedem outra abertura: ela desfaz a transação aberta.
        Task { if refused == nil, failure == nil { await refreshPieces() } else { await reopen() } }
    }

    // MARK: Comandos

    func run(_ sql: String? = nil) async {
        let text = (sql ?? input).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !running else { return }
        if !opened { await loadIfNeeded() }
        running = true
        let start = Date.now, signal = StopSignal()
        stopSignal = signal
        let clock = Task {
            try await Task.sleep(for: .seconds(1))
            // O comando pode ter acabado entre o fim da espera e a volta para cá.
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
        // A árvore à mostra passa a ser a da tabela ou do índice que acabou de nascer.
        if case .result(let result) = outcome, result.ok, text.uppercased().hasPrefix("CREATE") {
            treeRoot = overview.schema.last?.name ?? treeRoot
        }
    }

    /// Para o comando que está rodando. O arquivo volta ao que era antes dele.
    func stop() { stopSignal?.set() }

    /// Duas conexões somam ao mesmo saldo: a segunda leu antes do commit da primeira e é recusada.
    func playLostUpdate() async {
        if !opened { await loadIfNeeded() }
        for (sql, name) in Self.lostUpdateScript(language, existing: overview.schema.map(\.name)) {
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

    // MARK: SQLite e exportar

    /// A última consulta que deu certo, para rodar de novo no SQLite. Um comando que deu certo depois
    /// dela (um INSERT, um ALTER TABLE) mudou o que ela leria, e então não há o que comparar.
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

    /// Grava o arquivo e, no modo WAL com quadros, o -wal ao lado, com o mesmo nome e `-wal` no fim:
    /// é assim que o sqlite3 o acha.
    func export() async {
        guard let bytes = await engine.bytes() else { return }
        let walData = await engine.walBytes()
        let panel = NSSavePanel()
        panel.nameFieldStringValue = t("pocket.db", "bolso.db")
        panel.allowedContentTypes = [UTType(filenameExtension: "db") ?? .data]
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try bytes.write(to: url)
            let walURL = URL(fileURLWithPath: url.path + "-wal")
            if let walData {
                try walData.write(to: walURL)
            } else if FileManager.default.fileExists(atPath: walURL.path) {
                // Um -wal velho ao lado faria o sqlite3 ler páginas que não são deste arquivo.
                try FileManager.default.removeItem(at: walURL)
            }
        } catch {
            check = .failed(t("Could not save: \(error.localizedDescription)", "Não deu para salvar: \(error.localizedDescription)"))
        }
    }

    /// Os comandos que aparecem como sugestão: do banco vazio ao índice, ao plano e ao log.
    func suggestions() -> [String] {
        let tables = overview.schema.filter { !$0.isIndex }
        guard let table = tables.first else {
            return [t("CREATE TABLE customer (id INTEGER PRIMARY KEY, name TEXT, balance REAL)",
                      "CREATE TABLE cliente (id INTEGER PRIMARY KEY, nome TEXT, saldo REAL)")]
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

    /// A primeira coluna TEXT de um CREATE TABLE.
    static func textColumn(_ sql: String) -> String? {
        guard let open = sql.firstIndex(of: "("), let close = sql.lastIndex(of: ")") else { return nil }
        for column in sql[sql.index(after: open)..<close].split(separator: ",") {
            let words = column.split(separator: " ")
            if words.count >= 2, words[1].uppercased() == "TEXT" { return String(words[0]) }
        }
        return nil
    }

    static func lostUpdateScript(_ language: AppLanguage, existing: [String]) -> [(String, String)] {
        let pt = language == .pt
        let table = pt ? "conta_exemplo" : "sample_account"
        let balance = pt ? "saldo" : "balance"
        let read = "SELECT \(balance) FROM \(table) WHERE id = 1"
        func write(_ value: Int) -> String { "UPDATE \(table) SET \(balance) = \(value) WHERE id = 1" }
        return [
            ("PRAGMA journal_mode = WAL", "A"),
            (existing.contains(table) ? "DELETE FROM \(table)" : "CREATE TABLE \(table) (id INTEGER PRIMARY KEY, \(balance) INTEGER)", "A"),
            ("INSERT INTO \(table) VALUES (1, 100)", "A"),
            ("BEGIN", "A"), (read, "A"),
            ("BEGIN", "B"), (read, "B"),
            (write(110), "A"), ("COMMIT", "A"),
            (write(120), "B"), ("ROLLBACK", "B"),
            ("BEGIN", "B"), (read, "B"), (write(130), "B"), ("COMMIT", "B"),
        ]
    }

    /// `-scenario demo`: o laboratório já aberto com uma tabela, um índice e algumas consultas,
    /// para conferir a tela. `-scenario wal` continua no modo WAL, com uma transação aberta na
    /// conexão A e a B lendo o snapshot de antes dela. `-scenario types` mostra a afinidade: uma
    /// tabela sem STRICT convertendo o que dá, e uma STRICT recusando o resto. `-scenario alter`
    /// acrescenta uma coluna com DEFAULT, insere uma linha que tem o valor e renomeia uma coluna: as
    /// linhas antigas, mais curtas, aparecem nas células da página.
    static func demoScript(_ name: String, _ language: AppLanguage) -> [(String, String)]? {
        let pt = language == .pt
        let table = pt ? "cliente" : "customer"
        let base = pt ? [
            "CREATE TABLE cliente (id INTEGER PRIMARY KEY, nome TEXT, saldo REAL)",
            ".fill cliente 400",
            "CREATE INDEX cliente_nome ON cliente(nome)",
            "SELECT * FROM cliente WHERE id = 42",
            "INSERT INTO cliente VALUES (1000, 'nova cliente', 10.5)",
        ] : [
            "CREATE TABLE customer (id INTEGER PRIMARY KEY, name TEXT, balance REAL)",
            ".fill customer 400",
            "CREATE INDEX customer_name ON customer(name)",
            "SELECT * FROM customer WHERE id = 42",
            "INSERT INTO customer VALUES (1000, 'new customer', 10.5)",
        ]
        switch name {
        case "demo": return base.map { ($0, "A") }
        case "wal":
            return base.map { ($0, "A") } + [
                ("PRAGMA journal_mode = WAL", "A"),
                (".fill \(table) 30", "A"),
                ("BEGIN", "A"),
                ("DELETE FROM \(table) WHERE id < 100", "A"),
                ("SELECT count(*) FROM \(table)", "B"),
            ]
        case "types":
            let reading = pt ? "leitura" : "reading"
            return [
                "CREATE TABLE \(reading) (id INTEGER PRIMARY KEY, at INTEGER, temp REAL, label VARCHAR(20), raw)",
                "INSERT INTO \(reading) VALUES (1, '12', 21, 7, '7'), (2, 'noon', 'n/a', 7.5, 7), (' 3 ', '1e3', '-2.5', 0.1, NULL)",
                "CREATE TABLE tight (id INTEGER PRIMARY KEY, n INTEGER, r REAL) STRICT",
                "INSERT INTO tight VALUES (1, '42', 3)",
                "INSERT INTO tight VALUES (2, 'x', 1)",
                "SELECT * FROM \(reading) WHERE at = '12' OR label = 7.5",
                "SELECT * FROM \(reading)",
            ].map { ($0, "A") }
        case "alter":
            let extra = pt ? [
                "ALTER TABLE cliente ADD COLUMN vip INTEGER DEFAULT 0",
                "INSERT INTO cliente VALUES (1001, 'cliente vip', 99.5, 1)",
                "ALTER TABLE cliente RENAME COLUMN saldo TO credito",
                "SELECT * FROM cliente WHERE id >= 400",
            ] : [
                "ALTER TABLE customer ADD COLUMN vip INTEGER DEFAULT 0",
                "INSERT INTO customer VALUES (1001, 'vip customer', 99.5, 1)",
                "ALTER TABLE customer RENAME COLUMN balance TO credit",
                "SELECT * FROM customer WHERE id >= 400",
            ]
            return (base + extra).map { ($0, "A") }
        default: return nil
        }
    }
}
