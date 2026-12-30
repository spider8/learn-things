import Foundation
import LearnCore
import LearnUI
import Observation
import SQLCore

/// O laboratório de concorrência ao vivo: duas sessões de verdade no banco loja (A e B), cada
/// uma na sua conexão, e um observador que lê `pg_stat_activity`, `pg_locks` e as páginas da
/// tabela sem participar das transações. Um comando bloqueado simplesmente não volta até o
/// lock ser liberado; enquanto isso a outra sessão continua livre.
@MainActor
@Observable
final class ConcurrencyLab {
    typealias Side = ConcurrencySide
    typealias Isolation = IsolationLevel

    enum Mode: String, CaseIterable, Hashable {
        case scenario
        case free

        func label(for lang: AppLanguage) -> String {
            switch self {
            case .scenario: lang.t("Scenarios", "Roteiros")
            case .free: lang.t("Free", "Livre")
            }
        }
    }

    struct Entry: Identifiable {
        enum State {
            case pending
            case running
            case waiting(blockers: [Int32])
            /// Um resultado por comando do texto, nunca vazio.
            case done([PGResult])
            case failed(PGError)
        }

        let id: Int
        let side: Side
        var sql: String
        var note: String?
        var state: State = .pending
        /// No modo livre, o que os comandos antes do que falhou devolveram.
        var beforeError: [PGResult] = []
        /// Os avisos do servidor, como o de um COMMIT sem transação aberta.
        var notices: [String] = []
        /// No modo livre, o que apareceu mudado no servidor quando ele terminou: um CREATE ROLE numa transação só
        /// aparece no COMMIT dela.
        var serverChanges: Set<ServerState.Kind> = []
        /// Esperou por um lock antes de terminar ("desbloqueada · UPDATE 1").
        var waited = false

        var isWaiting: Bool { if case .waiting = state { true } else { false } }
        var isPending: Bool { if case .pending = state { true } else { false } }
    }

    /// Uma versão física (tupla) da linha observada.
    struct Version: Identifiable, Hashable {
        let ctid: String
        let xmin: String
        let xmax: String
        let rowID: String
        let value: String?
        /// committed, in progress, aborted (de `txid_status`).
        let xminStatus: String?
        /// none, update, lock, multi, invalid, unknown.
        let xmaxKind: String
        let xmaxStatus: String?
        var seenBy: Set<Side> = []

        var id: String { ctid }

        /// Já estava morta quando as sessões abriram: sobra de outra execução, que o VACUUM ainda não levou.
        func isLeftover(before first: Int64) -> Bool {
            if xminStatus == "aborted", let created = Int64(xmin), created < first { return true }
            guard xmaxKind == "update", xmaxStatus != "in progress", xmaxStatus != "aborted", let ended = Int64(xmax) else { return false }
            return ended < first
        }
    }

    private(set) var language: AppLanguage
    var mode: Mode = .scenario {
        didSet { if mode != oldValue { reset() } }
    }
    var scenario: ConcurrencyScenario {
        didSet { if scenario != oldValue { reset() } }
    }
    var isolation: Isolation = .readCommitted {
        didSet { if isolation != oldValue, mode == .scenario { reset() } }
    }
    var freeSQL: [Side: String]
    var freeRowID = 1 {
        didSet { if freeRowID != oldValue { Task { await refresh() } } }
    }

    private(set) var entries: [Entry]
    /// Os roteiros no idioma atual; `ConcurrencyContent.load` nunca devolve a lista vazia.
    private(set) var scenarios: [ConcurrencyScenario]
    /// O texto do modo livre no idioma atual.
    private(set) var free: ConcurrencyFreeMode

    init(language: AppLanguage, content: ConcurrencyContent) {
        self.language = language
        self.scenarios = content.scenarios
        self.free = content.free
        self.scenario = content.scenarios[0]
        self.freeSQL = Self.defaultFreeSQL
        self.entries = content.scenarios[0].entries(.readCommitted)
    }

    private static let defaultFreeSQL: [Side: String] = [
        .a: "UPDATE produtos SET estoque = estoque - 1\nWHERE id = 1;",
        .b: "SELECT id, estoque FROM produtos\nWHERE id = 1;",
    ]

    /// Troca o texto (títulos, notas, desfechos) sem mexer no que está rodando: o SQL de cada
    /// passo é o mesmo nos dois idiomas.
    func setLanguage(_ newLanguage: AppLanguage, content: ConcurrencyContent) {
        guard newLanguage != language else { return }
        language = newLanguage
        scenarios = content.scenarios
        free = content.free
        guard let translated = content.scenarios.first(where: { $0.id == scenario.id }) else { return }
        scenario = translated
        guard mode == .scenario else { return }
        let notes = translated.entries(isolation).map(\.note)
        for i in entries.indices where notes.indices.contains(i) { entries[i].note = notes[i] }
    }
    /// Quantos passos já começaram.
    private(set) var cursor = 0
    /// Quantas vezes a linha do tempo recomeçou. O cursor não serve para saber: antes do primeiro passo ele já é 0.
    private(set) var restarts = 0
    private(set) var playing = false
    /// Passo em andamento em cada sessão.
    private(set) var running: [Side: Int] = [:]
    private(set) var pids: [Side: Int32] = [:]
    /// Os xids que cada sessão recebeu, do mais antigo ao atual.
    private(set) var xids: [Side: [String]] = [:]
    /// `pg_stat_activity.state` de cada sessão, ou `closed` quando a conexão dela já não existe.
    private(set) var states: [Side: String] = [:]
    static let closed = "closed"
    private(set) var waitingLocks = 0
    private(set) var versions: [Version] = []
    /// Quem está numa transação SERIALIZABLE: o painel não pergunta o que ela vê (`probe`), e diz isso.
    private(set) var unasked: [Side] = []
    private(set) var usesPageInspect = true
    private(set) var problem: String?
    /// Os passos do modo livre depois dos quais o aluno saiu da tela, e as conexões fecharam.
    private(set) var departures: Set<Int> = []
    /// Texto curto quando o roteiro terminou e os valores originais voltaram para a tabela.
    private(set) var restoredNote: String?

    @ObservationIgnored private var db: DatabaseService?
    @ObservationIgnored private var sessions: [Side: PGConnection] = [:]
    @ObservationIgnored private var observer: PGConnection?
    @ObservationIgnored private var preparing: Task<Void, Error>?
    @ObservationIgnored private var resetting: Task<Void, Never>?
    @ObservationIgnored private var pollTask: Task<Void, Never>?
    @ObservationIgnored private var playTask: Task<Void, Never>?
    @ObservationIgnored private var playToken: UUID?
    /// Os valores da linha observada antes de o roteiro pôr os dele (`watch.start`), com a linha a que se referem.
    @ObservationIgnored private var originals: (watch: ConcurrencyWatch, values: [(id: Int, value: String?)])?
    /// O primeiro xid livre quando as sessões abriram, para separar as versões desta execução.
    @ObservationIgnored private var firstXID: Int64?
    @ObservationIgnored private var tx: [Side: TransactionTrace] = [:]
    @ObservationIgnored private var lastRead: [Side: String] = [:]
    /// O servidor como o observador o leu por último, para dizer o que cada comando do modo livre mudou nele.
    @ObservationIgnored private var server: ServerState?
    /// O estado em que o último comando de cada sessão a deixou. As leituras do painel também passam pela conexão, e no
    /// meio de uma delas o `pg_stat_activity` diz `active`.
    @ObservationIgnored private var settled: [Side: String] = [:]
    /// Sobe a cada recomeço: respostas de comandos antigos são descartadas.
    @ObservationIgnored private var epoch = 0

    func bind(_ db: DatabaseService) {
        self.db = db
    }

    var watch: ConcurrencyWatch {
        mode == .scenario
            ? scenario.watch
            : ConcurrencyWatch(
                table: "produtos",
                ids: [freeRowID],
                column: "estoque"
            )
    }

    var isFinished: Bool { mode == .scenario && cursor == entries.count && running.isEmpty }

    /// Um passo acabou de começar e ainda não terminou nem foi visto esperando um lock: o
    /// próximo só sai depois disso, senão a ordem dos acontecimentos fica por conta da sorte.
    private var settling: Bool {
        running.values.contains { i in
            if case .running = entries[i].state { true } else { false }
        }
    }

    var canStep: Bool {
        mode == .scenario && cursor < entries.count && !settling && running[entries[cursor].side] == nil
    }

    func isBusy(_ side: Side) -> Bool { running[side] != nil }

    func side(ofPID pid: Int32) -> Side? { pids.first { $0.value == pid }?.key }

    func currentXID(_ side: Side) -> String? { xids[side]?.last }

    /// Qual sessão recebeu este xid, para as versões da linha dizerem "criada por A".
    func owner(ofXID xid: String) -> Side? {
        Side.allCases.first { xids[$0]?.contains(xid) == true }
    }

    func step() {
        guard canStep else { return }
        let i = cursor
        cursor += 1
        start(i)
    }

    func togglePlay() {
        if playing {
            stopPlaying()
            return
        }
        guard mode == .scenario, cursor < entries.count else { return }
        playing = true
        let token = UUID()
        playToken = token
        playTask = Task {
            while self.playToken == token, self.cursor < self.entries.count {
                if self.canStep {
                    self.step()
                    try? await Task.sleep(for: .milliseconds(900))
                } else {
                    try? await Task.sleep(for: .milliseconds(120))
                }
            }
            if self.playToken == token { self.stopPlaying() }
        }
    }

    private func stopPlaying() {
        playing = false
        playToken = nil
        playTask?.cancel()
        playTask = nil
    }

    /// Modo livre: roda o texto do editor (ou um BEGIN/COMMIT/ROLLBACK) na sessão.
    func run(_ side: Side, _ sql: String) {
        let text = sql.trimmingCharacters(in: .whitespacesAndNewlines)
        guard mode == .free, !text.isEmpty, running[side] == nil else { return }
        entries.append(Entry(id: entries.count, side: side, sql: text, note: nil))
        cursor = entries.count
        start(entries.count - 1)
    }

    func begin(_ side: Side) {
        run(side, "BEGIN ISOLATION LEVEL \(isolation.rawValue);")
    }

    /// Desfaz as duas transações, devolve os valores originais da linha observada e fecha as
    /// conexões. O próximo passo abre conexões novas.
    func reset(restore: Bool = true) {
        disconnect(restore: restore)
        departures = []
        entries = mode == .scenario ? scenario.entries(isolation) : []
        cursor = 0
        restarts += 1
    }

    /// Ao sair da tela. No modo livre a linha do tempo fica, com a marca de onde as conexões fecharam;
    /// o roteiro recomeça.
    func leave() {
        guard mode == .free, let last = entries.indices.last else { return reset() }
        for i in running.values {
            entries[i].state = .failed(PGError(code: PGError.canceledCode, message: language.t(
                "Canceled when you left this screen.", "Interrompido quando você saiu desta tela.")))
        }
        disconnect(restore: true)
        departures.insert(last)
    }

    private func disconnect(restore: Bool) {
        epoch += 1
        stopPlaying()
        pollTask?.cancel()
        pollTask = nil
        let connections = Array(sessions.values)
        let observer = self.observer
        let originals = restore ? self.originals : nil
        sessions = [:]
        self.observer = nil
        self.originals = nil
        preparing = nil
        running = [:]
        pids = [:]
        xids = [:]
        states = [:]
        tx = [:]
        settled = [:]
        lastRead = [:]
        server = nil
        firstXID = nil
        waitingLocks = 0
        versions = []
        unasked = []
        problem = nil
        restoredNote = nil
        let previous = resetting
        resetting = Task {
            await previous?.value
            for c in connections { c.cancel() }
            // Juntos: se B espera um lock de A, o ROLLBACK de B só volta depois do de A.
            await withTaskGroup(of: Void.self) { group in
                for c in connections {
                    group.addTask { _ = try? await c.perform { try $0.execNow("ROLLBACK") } }
                }
            }
            if let originals, let observer {
                let sql = Self.restoreSQL(originals.watch, originals.values)
                _ = try? await observer.perform { try $0.execNow(sql) }
            }
        }
    }

    /// Na saída do app: desfaz as transações, devolve os valores e espera tudo terminar.
    func finish() async {
        reset()
        await resetting?.value
    }

    /// `pg_locks` das duas sessões, para o popover.
    func fetchLocks() async -> Result<PGResult, PGError>? {
        guard let observer, let a = pids[.a], let b = pids[.b] else { return nil }
        let sessCol = language.t("session", "sessão")
        let relCol = language.t("relation", "relação")
        let sql = """
            SELECT CASE l.pid WHEN \(a) THEN 'A' ELSE 'B' END AS \(sessCol), l.locktype, l.relation::regclass AS \(relCol),
                   l.page, l.tuple, l.virtualxid, l.transactionid, l.mode, l.granted
            FROM pg_locks l
            WHERE l.pid IN (\(a), \(b))
            ORDER BY 1, l.granted DESC, l.locktype
            """
        do {
            return .success(try await observer.perform { try $0.execNow(sql).result })
        } catch {
            return .failure(Self.pgError(error, language: language))
        }
    }

    private func start(_ i: Int) {
        let side = entries[i].side
        running[side] = i
        entries[i].state = .running
        problem = nil
        let epoch = epoch
        Task {
            do {
                try await prepare()
            } catch {
                guard epoch == self.epoch else { return }
                self.finish(i, side, .failure(Self.pgError(error, language: self.language)))
                self.problem = Self.pgError(error, language: self.language).message
                return
            }
            guard epoch == self.epoch else { return }
            if self.mode == .free, await self.isGone(side) {
                guard epoch == self.epoch else { return }
                await self.reportGone(i, side)
                return
            }
            guard epoch == self.epoch, let connection = self.sessions[side] else { return }
            let lastVal = self.lastRead[side] ?? "NULL"
            let sql = self.entries[i].sql
                .replacingOccurrences(of: ":lido", with: lastVal)
            self.entries[i].sql = sql
            // Com a outra sessão no meio de um comando, a leitura de antes já serve, e a mudança é de quem terminar primeiro.
            if self.mode == .free, self.running.count == 1 { self.server = await self.readServer() }
            guard epoch == self.epoch else { return }
            self.startPolling()
            // Um de cada vez, como no psql e no Editor: a libpq só devolve o resultado do último.
            let statements = SQLText.split(sql).map(\.text)
            let ran = await Self.run(statements.isEmpty ? [sql] : statements, on: connection)
            let outcome: Result<[PGResult], PGError> = ran.failure.map { .failure(Self.pgError($0, language: self.language)) } ?? .success(ran.results)
            guard epoch == self.epoch else { return }
            if ran.failure != nil { self.entries[i].beforeError = ran.results }
            self.entries[i].notices = ran.notices
            self.settled[side] = ran.state
            self.tx[side, default: TransactionTrace()].follow(statements.prefix(ran.results.count).joined(separator: ";\n"))
            self.finish(i, side, outcome)
            await self.noteServerChanges(i)
            await self.refresh()
            await self.restoreIfFinished()
        }
    }

    private func readServer() async -> ServerState? {
        try? await observer?.perform { try ServerState($0) }
    }

    private func noteServerChanges(_ i: Int) async {
        guard mode == .free, let before = server else { return }
        let epoch = epoch
        guard let now = await readServer(), epoch == self.epoch else { return }
        entries[i].serverChanges = now.changes(since: before)
        server = now
    }

    private struct Ran: Sendable {
        /// Até o primeiro erro.
        var results: [PGResult] = []
        var notices: [String] = []
        var failure: (any Error)?
        var state = "idle"
    }

    nonisolated private static func run(_ statements: [String], on connection: PGConnection) async -> Ran {
        do {
            return try await connection.perform { c in
                var ran = Ran()
                for statement in statements {
                    do {
                        let (result, notices) = try c.execNow(statement)
                        ran.results.append(result)
                        ran.notices += notices
                    } catch {
                        ran.failure = error
                        break
                    }
                }
                ran.state = c.isInFailedTransaction ? "idle in transaction (aborted)" : c.isInTransaction ? "idle in transaction" : "idle"
                return ran
            }
        } catch {
            return Ran(failure: error)
        }
    }

    /// A outra sessão pode ter derrubado esta com pg_terminate_backend, ou um prazo dela venceu. A libpq só percebe
    /// no comando seguinte, então quem responde é o observador.
    private func isGone(_ side: Side) async -> Bool {
        guard let connection = sessions[side], let observer else { return false }
        guard connection.isAlive else { return true }
        let rows = try? await observer.perform { try $0.execNow("SELECT 1 FROM pg_stat_activity WHERE pid = \(connection.backendPID)").result.rows }
        return rows?.isEmpty == true
    }

    /// Como no psql, o primeiro comando depois da queda não roda: ele conta o que houve, e a sessão volta noutra conexão,
    /// sem a transação que tinha.
    private func reportGone(_ i: Int, _ side: Side) async {
        let wasOpen = tx[side]?.isOpen == true
        sessions[side] = nil
        let epoch = epoch
        try? await prepare()
        guard epoch == self.epoch else { return }
        settled[side] = "idle"
        finish(i, side, .failure(PGError(code: "57P01", message: language.t(
            "The server had already closed this session's connection"
                + (wasOpen ? ", and rolled back the transaction that was open in it. " : ". ")
                + "This statement did not run. The session now has another connection: run it again.",
            "O servidor já tinha fechado a conexão desta sessão"
                + (wasOpen ? " e desfeito a transação que estava aberta nela. " : ". ")
                + "Este comando não rodou. A sessão já tem outra conexão: rode de novo."))))
        await refresh()
    }

    private func finish(_ i: Int, _ side: Side, _ outcome: Result<[PGResult], PGError>) {
        running[side] = nil
        switch outcome {
        case .success(let results):
            entries[i].state = .done(results)
            if let result = results.last(where: \.hasRows), let first = result.rows.first?.first, let value = first {
                lastRead[side] = value
            }
        case .failure(var error):
            if error.code == "08006", tx[side]?.isOpen == true {
                error.message += language.t(" The transaction that was open was rolled back.", " A transação que estava aberta foi desfeita.")
            }
            entries[i].state = .failed(error)
            guard ["08001", "08006", "57P01"].contains(error.code) else { return }
            tx[side] = TransactionTrace()
            // No modo livre o próximo comando já abre outra conexão, e o erro do passo diz isso. O roteiro perdeu a
            // transação dele: só recomeçar resolve, e o passo não pode aconselhar outra coisa.
            guard mode == .scenario else { return }
            let dropped = language.t("The connection to PostgreSQL dropped.", "A conexão com o PostgreSQL caiu.")
            entries[i].state = .failed(PGError(code: error.code, message: dropped))
            problem = dropped + language.t(" Restart the lab.", " Recomece o laboratório.")
        }
    }

    /// De onde sai o que a sessão vê. Ler de dentro dela só é inofensivo fora de transação, ou depois da primeira
    /// consulta dela: a leitura do painel tiraria a foto de REPEATABLE READ, e o SET TRANSACTION que o aluno ainda
    /// pode mandar daria 25001. Em READ COMMITTED sem consulta nenhuma, ela vê o que o observador vê. Em
    /// SERIALIZABLE a leitura criaria dependências.
    private func probe(_ side: Side) -> PGConnection? {
        let t = tx[side] ?? TransactionTrace()
        guard t.isOpen else { return sessions[side] }
        switch t.isolation {
        case .readCommitted: return t.hasSnapshot ? sessions[side] : observer
        case .repeatableRead: return t.hasSnapshot ? sessions[side] : nil
        case .serializable: return nil
        }
    }

    private var connected: Bool {
        observer?.isAlive == true && Side.allCases.allSatisfy { sessions[$0]?.isAlive == true }
    }

    private func prepare() async throws {
        if let resetting { await resetting.value }
        if let preparing { return try await preparing.value }
        guard !connected else { return }
        let task = Task { try await self.openConnections() }
        preparing = task
        defer { preparing = nil }
        try await task.value
    }

    private func openConnections() async throws {
        guard let db, db.isReady else { throw PGError(message: language.t("PostgreSQL is not ready yet.", "O PostgreSQL ainda não está pronto.")) }
        let epoch = epoch
        var opened: [Side: PGConnection] = [:]
        for side in Side.allCases {
            if let c = sessions[side], c.isAlive {
                opened[side] = c
            } else {
                opened[side] = try await db.openSession(language.t("session \(side.rawValue)", "sessão \(side.rawValue)"))
            }
        }
        let observer: PGConnection
        if let current = self.observer, current.isAlive {
            observer = current
        } else {
            observer = try await db.openSession(language.t("observer", "observador"))
        }
        let watch = watch
        let capture = mode == .scenario && originals == nil
        let (pageinspect, values) = try await observer.perform { c -> (Bool, [(id: Int, value: String?)]) in
            // O observador nunca deve ficar preso atrás de um lock das sessões.
            try c.execNow("SET lock_timeout = '3s'")
            let ext = try c.execNow("SELECT 1 FROM pg_extension WHERE extname = 'pageinspect'").result.rows.count == 1
            guard capture else { return (ext, []) }
            let ids = watch.ids.map(String.init).joined(separator: ", ")
            let rows = try c.execNow("SELECT id, \(watch.column)::text FROM \(watch.table) WHERE id IN (\(ids))").result.rows
            // Na ordem dos ids do roteiro: sem isso, a ordem é a das linhas na página, que os UPDATEs mudam.
            return (ext, watch.ids.compactMap { id in rows.first { $0[0] == String(id) }.map { (id: id, value: $0[1]) } })
        }
        guard epoch == self.epoch else { throw CancellationError() }
        sessions = opened
        self.observer = observer
        pids = opened.mapValues(\.backendPID)
        usesPageInspect = pageinspect
        if capture {
            // Guardar antes de mudar: um Recomeçar no meio disto já sabe o que devolver.
            originals = (watch, values)
            if let start = watch.start {
                let sql = Self.restoreSQL(watch, zip(watch.ids, start).map { (id: $0, value: $1) })
                _ = try await observer.perform { try $0.execNow(sql) }
            }
        }
        guard firstXID == nil else { return }
        let next = try await observer.perform { try $0.execNow("SELECT pg_snapshot_xmax(pg_current_snapshot())::text").result.rows.first?.first ?? nil }
        guard epoch == self.epoch else { throw CancellationError() }
        firstXID = next.flatMap { Int64($0) }
    }

    private func startPolling() {
        guard pollTask == nil else { return }
        let epoch = epoch
        pollTask = Task {
            while self.epoch == epoch, !self.running.isEmpty {
                try? await Task.sleep(for: .milliseconds(200))
                await self.pollActivity()
            }
            if self.epoch == epoch { self.pollTask = nil }
        }
    }

    /// Lê o estado das duas sessões no observador e marca quem está esperando um lock.
    private func pollActivity() async {
        guard let observer, let a = pids[.a], let b = pids[.b] else { return }
        let epoch = epoch
        let sql = """
            SELECT pid, backend_xid::text, state, wait_event_type, pg_blocking_pids(pid)::text,
                   (SELECT count(*) FROM pg_locks l WHERE l.pid IN (\(a), \(b)) AND NOT l.granted)
            FROM pg_stat_activity
            WHERE pid IN (\(a), \(b))
            """
        guard let rows = try? await observer.perform({ try $0.execNow(sql).result.rows }), epoch == self.epoch else { return }
        var waiting = 0
        for (side, pid) in pids where running[side] == nil && !rows.contains(where: { $0[0] == String(pid) }) { states[side] = Self.closed }
        for row in rows {
            guard let pid = row[0].flatMap({ Int32($0) }), let side = side(ofPID: pid) else { continue }
            if let xid = row[1], xids[side]?.last != xid { xids[side, default: []].append(xid) }
            states[side] = running[side] == nil ? settled[side] ?? row[2] : row[2]
            waiting = row[5].flatMap { Int($0) } ?? 0
            guard let i = running[side] else { continue }
            let blockers = (row[4] ?? "").trimmingCharacters(in: CharacterSet(charactersIn: "{}"))
                .split(separator: ",").compactMap { Int32($0) }
            if row[3] == "Lock" {
                entries[i].state = .waiting(blockers: blockers)
                entries[i].waited = true
            }
        }
        waitingLocks = waiting
    }

    private func refresh() async {
        guard let observer else { return }
        await pollActivity()
        let epoch = epoch
        let watch = watch
        let pageinspect = usesPageInspect
        let sql = pageinspect ? Self.pageSQL(watch) : Self.visibleSQL(watch)
        let physical = try? await observer.perform { try Self.versions($0.execNow(sql).result) }
        var seen: [Side: [Version]] = [:]
        for side in Side.allCases where running[side] == nil && states[side] != Self.closed {
            guard let c = probe(side) else { continue }
            let row = Self.visibleSQL(watch)
            seen[side] = try? await c.perform { try Self.versions($0.execNow(row).result) }
        }
        guard epoch == self.epoch, var rows = physical else { return }
        if !pageinspect {
            for version in seen.values.joined() where !rows.contains(where: { $0.ctid == version.ctid }) {
                rows.append(version)
            }
        }
        for i in rows.indices {
            for (side, visible) in seen where visible.contains(where: { $0.ctid == rows[i].ctid }) {
                rows[i].seenBy.insert(side)
            }
        }
        unasked = Side.allCases.filter { tx[$0].map { $0.isOpen && $0.isolation == .serializable } ?? false }
        versions = firstXID.map { first in rows.filter { !$0.isLeftover(before: first) } } ?? rows
    }

    /// O roteiro chegou ao fim com as duas sessões fora de transação: os valores alterados
    /// voltam ao original, e o painel continua mostrando como a linha ficou.
    private func restoreIfFinished() async {
        guard isFinished, let originals, let observer,
              Side.allCases.allSatisfy({ (states[$0] ?? "idle") == "idle" }) else { return }
        let epoch = epoch
        let sql = Self.restoreSQL(originals.watch, originals.values)
        guard (try? await observer.perform({ try $0.execNow(sql) })) != nil, epoch == self.epoch else { return }
        self.originals = nil
        let values = originals.values.map { $0.value ?? "NULL" }.joined(separator: ", ")
        restoredNote = language.t(
            "Scenario finished and \(originals.watch.column) was restored to its original value (\(values)): the loja database stays unchanged.",
            "O roteiro terminou e \(originals.watch.column) voltou ao valor original (\(values)): o banco loja fica como estava."
        )
    }

    private static func restoreSQL(_ watch: ConcurrencyWatch, _ originals: [(id: Int, value: String?)]) -> String {
        originals.map { row in
            let literal = row.value.map { "'" + $0.replacingOccurrences(of: "'", with: "''") + "'" } ?? "NULL"
            return "UPDATE \(watch.table) SET \(watch.column) = \(literal) WHERE id = \(row.id) AND \(watch.column) IS DISTINCT FROM \(literal)"
        }
        .joined(separator: ";\n")
    }

    /// As tuplas da linha direto da página, com pageinspect: inclusive as que nenhuma sessão vê.
    private static func pageSQL(_ watch: ConcurrencyWatch) -> String {
        let ids = watch.ids.map(String.init).joined(separator: ", ")
        let attnum = "(SELECT attnum FROM pg_attribute WHERE attrelid = '\(watch.table)'::regclass AND attname = '\(watch.column)')"
        return """
            WITH t AS (
              SELECT b.blk, h.lp, h.t_xmin, h.t_xmax, h.t_infomask,
                     tuple_data_split('\(watch.table)'::regclass, h.t_data, h.t_infomask, h.t_infomask2, h.t_bits) AS a
              FROM generate_series(0, (pg_relation_size('\(watch.table)') / current_setting('block_size')::int)::int - 1) AS b(blk),
                   heap_page_items(get_raw_page('\(watch.table)', b.blk)) AS h
              WHERE h.lp_flags = 1 AND h.t_data IS NOT NULL
            ), d AS (
              SELECT t.*, \(int4("a[1]")) AS id, a[\(attnum)] AS v FROM t
            )
            SELECT format('(%s,%s)', blk, lp), t_xmin::text, t_xmax::text, id::text, \(decode("v", watch.kind)),
                   CASE WHEN t_infomask & 768 = 768 THEN 'committed' ELSE txid_status(t_xmin::text::bigint) END,
                   CASE WHEN t_xmax::text = '0' THEN 'none'
                        WHEN t_infomask & 4096 <> 0 THEN 'multi'
                        WHEN t_infomask & 128 <> 0 THEN 'lock'
                        WHEN t_infomask & 2048 <> 0 THEN 'invalid'
                        ELSE 'update' END,
                   CASE WHEN t_xmax::text = '0' OR t_infomask & 6144 <> 0 THEN NULL
                        ELSE txid_status(t_xmax::text::bigint) END
            FROM d
            WHERE id IN (\(ids))
            ORDER BY id, age(t_xmin) DESC, blk, lp
            """
    }

    /// A linha como uma sessão a enxerga (a sonda), no mesmo formato de `pageSQL`.
    private static func visibleSQL(_ watch: ConcurrencyWatch) -> String {
        let ids = watch.ids.map(String.init).joined(separator: ", ")
        return """
            SELECT ctid::text, xmin::text, xmax::text, id::text, \(watch.column)::text,
                   txid_status(xmin::text::bigint), CASE WHEN xmax::text = '0' THEN 'none' ELSE 'unknown' END, NULL
            FROM \(watch.table)
            WHERE id IN (\(ids))
            ORDER BY ctid
            """
    }

    private static func int4(_ bytes: String) -> String {
        "(get_byte(\(bytes), 0) + get_byte(\(bytes), 1) * 256 + get_byte(\(bytes), 2) * 65536 + get_byte(\(bytes), 3)::bigint * 16777216)"
    }

    private static func decode(_ bytes: String, _ kind: ConcurrencyWatch.Kind) -> String {
        switch kind {
        case .integer: int4(bytes) + "::text"
        case .boolean: "(get_byte(\(bytes), 0) = 1)::text"
        }
    }

    nonisolated private static func versions(_ result: PGResult) -> [Version] {
        result.rows.map { r in
            Version(ctid: r[0] ?? "", xmin: r[1] ?? "", xmax: r[2] ?? "0", rowID: r[3] ?? "", value: r[4],
                    xminStatus: r[5], xmaxKind: r[6] ?? "none", xmaxStatus: r[7])
        }
    }

    private static func pgError(_ error: Error, language: AppLanguage = .en) -> PGError {
        if let e = error as? PGError { return e }
        if error is CancellationError { return PGError(message: language.t("Canceled.", "Interrompido.")) }
        return PGError(message: error.localizedDescription)
    }
}
