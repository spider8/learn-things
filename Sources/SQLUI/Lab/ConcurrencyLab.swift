import Foundation
import LearnCore
import LearnUI
import Observation
import SQLCore

/// The live concurrency lab: two real sessions on the store database (A and B), each on its own
/// connection, and an observer that reads `pg_stat_activity`, `pg_locks` and the table pages
/// without taking part in the transactions. A blocked command simply doesn't return until the lock
/// is released; meanwhile the other session stays free.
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
            /// One result per command in the text, never empty.
            case done([PGResult])
            case failed(PGError)
        }

        let id: Int
        let side: Side
        var sql: String
        var note: String?
        var state: State = .pending
        /// In free mode, what the commands before the one that failed returned.
        var beforeError: [PGResult] = []
        /// The server's notices, like that of a COMMIT with no open transaction.
        var notices: [String] = []
        /// In free mode, what showed up changed on the server when it finished: a CREATE ROLE in a
        /// transaction only appears at its COMMIT.
        var serverChanges: Set<ServerState.Kind> = []
        /// It waited for a lock before finishing ("desbloqueada · UPDATE 1").
        var waited = false

        var isWaiting: Bool { if case .waiting = state { true } else { false } }
        var isPending: Bool { if case .pending = state { true } else { false } }
    }

    /// A physical version (tuple) of the observed row.
    struct Version: Identifiable, Hashable {
        let ctid: String
        let xmin: String
        let xmax: String
        let rowID: String
        let value: String?
        /// committed, in progress, aborted (from `txid_status`).
        let xminStatus: String?
        /// none, update, lock, multi, invalid, unknown.
        let xmaxKind: String
        let xmaxStatus: String?
        var seenBy: Set<Side> = []

        var id: String { ctid }

        /// It was already dead when the sessions opened: left over from another run, which VACUUM
        /// hasn't taken yet.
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
    /// The scripts in the current language; `ConcurrencyContent.load` never returns an empty list.
    private(set) var scenarios: [ConcurrencyScenario]
    /// The free mode's text in the current language.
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
        .a: "UPDATE products SET stock = stock - 1\nWHERE id = 1;",
        .b: "SELECT id, stock FROM products\nWHERE id = 1;",
    ]

    /// Changes the text (titles, notes, outcomes) without touching what's running: each step's SQL
    /// is the same in both languages.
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
    /// How many steps have started.
    private(set) var cursor = 0
    /// How many times the timeline has restarted. The cursor can't tell: before the first step it's
    /// already 0.
    private(set) var restarts = 0
    private(set) var playing = false
    /// Step in progress in each session.
    private(set) var running: [Side: Int] = [:]
    private(set) var pids: [Side: Int32] = [:]
    /// The xids each session received, from the oldest to the current one.
    private(set) var xids: [Side: [String]] = [:]
    /// Each session's `pg_stat_activity.state`, or `closed` when its connection no longer exists.
    private(set) var states: [Side: String] = [:]
    static let closed = "closed"
    private(set) var waitingLocks = 0
    private(set) var versions: [Version] = []
    /// Who is in a SERIALIZABLE transaction: the panel doesn't ask what it sees (`probe`), and says so.
    private(set) var unasked: [Side] = []
    private(set) var usesPageInspect = true
    private(set) var problem: String?
    /// The free mode steps after which the learner left the screen, and the connections closed.
    private(set) var departures: Set<Int> = []
    /// Short text when the script finished and the original values went back to the table.
    private(set) var restoredNote: String?

    @ObservationIgnored private var db: DatabaseService?
    @ObservationIgnored private var sessions: [Side: PGConnection] = [:]
    @ObservationIgnored private var observer: PGConnection?
    @ObservationIgnored private var preparing: Task<Void, Error>?
    @ObservationIgnored private var resetting: Task<Void, Never>?
    @ObservationIgnored private var pollTask: Task<Void, Never>?
    @ObservationIgnored private var playTask: Task<Void, Never>?
    @ObservationIgnored private var playToken: UUID?
    /// The watched row's values from before the script sets its own (`watch.start`), with the row
    /// they belong to.
    @ObservationIgnored private var originals: (watch: ConcurrencyWatch, values: [(id: Int, value: String?)])?
    /// The first free xid when the sessions open, to tell this run's versions apart.
    @ObservationIgnored private var firstXID: Int64?
    @ObservationIgnored private var tx: [Side: TransactionTrace] = [:]
    @ObservationIgnored private var lastRead: [Side: String] = [:]
    /// The server as the observer last read it, to report what each free-mode command changes in it.
    @ObservationIgnored private var server: ServerState?
    /// The state each session's last command left it in. The panel's reads also go through the
    /// connection, and in the middle of one `pg_stat_activity` says `active`.
    @ObservationIgnored private var settled: [Side: String] = [:]
    /// Goes up on every restart: replies from old commands are discarded.
    @ObservationIgnored private var epoch = 0

    func bind(_ db: DatabaseService) {
        self.db = db
    }

    var watch: ConcurrencyWatch {
        mode == .scenario
            ? scenario.watch
            : ConcurrencyWatch(
                table: "products",
                ids: [freeRowID],
                column: "stock"
            )
    }

    var isFinished: Bool { mode == .scenario && cursor == entries.count && running.isEmpty }

    /// A step has just started and has neither finished nor been seen waiting for a lock: the next
    /// one only goes out after that, otherwise the order of events is left to luck.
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

    /// Which session got this xid, so the row versions can say "criada por A".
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

    /// Free mode: runs the editor text (or a BEGIN/COMMIT/ROLLBACK) in the session.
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

    /// Rolls back both transactions, restores the watched row's original values and closes the
    /// connections. The next step opens new ones.
    func reset(restore: Bool = true) {
        disconnect(restore: restore)
        departures = []
        entries = mode == .scenario ? scenario.entries(isolation) : []
        cursor = 0
        restarts += 1
    }

    /// On leaving the screen. In free mode the timeline stays, with a mark where the connections
    /// closed; the script starts over.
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
            // Together: if B is waiting for a lock held by A, B's ROLLBACK only returns after A's.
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

    /// On app exit: rolls back the transactions, restores the values and waits for everything to finish.
    func finish() async {
        reset()
        await resetting?.value
    }

    /// `pg_locks` for both sessions, for the popover.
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
                .replacingOccurrences(of: ":read", with: lastVal)
            self.entries[i].sql = sql
            // While the other session is in the middle of a command, the earlier read is good
            // enough, and the change belongs to whichever finishes first.
            if self.mode == .free, self.running.count == 1 { self.server = await self.readServer() }
            guard epoch == self.epoch else { return }
            self.startPolling()
            // One at a time, as in psql and the Editor: libpq only returns the last one's result.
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
        /// Up to the first error.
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

    /// The other session may have killed this one with pg_terminate_backend, or one of its timeouts
    /// expired. libpq only notices on the next command, so the observer answers.
    private func isGone(_ side: Side) async -> Bool {
        guard let connection = sessions[side], let observer else { return false }
        guard connection.isAlive else { return true }
        let rows = try? await observer.perform { try $0.execNow("SELECT 1 FROM pg_stat_activity WHERE pid = \(connection.backendPID)").result.rows }
        return rows?.isEmpty == true
    }

    /// As in psql, the first command after the drop doesn't run: it reports what happened, and the
    /// session comes back on another connection, without the transaction it had.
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
            // In free mode the next command already opens another connection, and the step's error
            // says so. The script has lost its transaction: only restarting fixes it, and the step
            // can't advise anything else.
            guard mode == .scenario else { return }
            let dropped = language.t("The connection to PostgreSQL dropped.", "A conexão com o PostgreSQL caiu.")
            entries[i].state = .failed(PGError(code: error.code, message: dropped))
            problem = dropped + language.t(" Restart the lab.", " Recomece o laboratório.")
        }
    }

    /// Where what the session sees is read from. Reading from inside it is only harmless outside a
    /// transaction, or after its first query: the panel's read would take the REPEATABLE READ
    /// snapshot, and a SET TRANSACTION the learner may still send would raise 25001. In READ
    /// COMMITTED with no query yet, it sees what the observer sees. In SERIALIZABLE the read would
    /// create dependencies.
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
            // The observer must never get stuck behind a lock held by the sessions.
            try c.execNow("SET lock_timeout = '3s'")
            let ext = try c.execNow("SELECT 1 FROM pg_extension WHERE extname = 'pageinspect'").result.rows.count == 1
            guard capture else { return (ext, []) }
            let ids = watch.ids.map(String.init).joined(separator: ", ")
            let rows = try c.execNow("SELECT id, \(watch.column)::text FROM \(watch.table) WHERE id IN (\(ids))").result.rows
            // In the order of the script's ids: without this, the order is that of the rows on the
            // page, which UPDATEs change.
            return (ext, watch.ids.compactMap { id in rows.first { $0[0] == String(id) }.map { (id: id, value: $0[1]) } })
        }
        guard epoch == self.epoch else { throw CancellationError() }
        sessions = opened
        self.observer = observer
        pids = opened.mapValues(\.backendPID)
        usesPageInspect = pageinspect
        if capture {
            // Save before changing: a restart in the middle of this already knows what to put back.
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

    /// Reads both sessions' state on the observer and flags whoever is waiting for a lock.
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

    /// The script has reached the end with both sessions outside a transaction: the changed values
    /// go back to the original, and the panel keeps showing how the row ended up.
    private func restoreIfFinished() async {
        guard isFinished, let originals, let observer,
              Side.allCases.allSatisfy({ (states[$0] ?? "idle") == "idle" }) else { return }
        let epoch = epoch
        let sql = Self.restoreSQL(originals.watch, originals.values)
        guard (try? await observer.perform({ try $0.execNow(sql) })) != nil, epoch == self.epoch else { return }
        self.originals = nil
        let values = originals.values.map { $0.value ?? "NULL" }.joined(separator: ", ")
        restoredNote = language.t(
            "Scenario finished and \(originals.watch.column) was restored to its original value (\(values)): the store database stays unchanged.",
            "O roteiro terminou e \(originals.watch.column) voltou ao valor original (\(values)): o banco store fica como estava."
        )
    }

    private static func restoreSQL(_ watch: ConcurrencyWatch, _ originals: [(id: Int, value: String?)]) -> String {
        originals.map { row in
            let literal = row.value.map { "'" + $0.replacingOccurrences(of: "'", with: "''") + "'" } ?? "NULL"
            return "UPDATE \(watch.table) SET \(watch.column) = \(literal) WHERE id = \(row.id) AND \(watch.column) IS DISTINCT FROM \(literal)"
        }
        .joined(separator: ";\n")
    }

    /// The row's tuples straight from the page, with pageinspect: including the ones no session sees.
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

    /// The row as a session sees it (the probe), in the same format as `pageSQL`.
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
