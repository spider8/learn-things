import Foundation
import LearnCore
import LearnUI
import Observation
import SQLCore

/// A request to the store database, which runs one thing at a time: the request says whether it's
/// its turn yet, and a card's Interromper cancels only its own.
@MainActor
@Observable
final class QueryTicket {
    fileprivate(set) var waiting = false
    @ObservationIgnored fileprivate var turn: CheckedContinuation<Void, any Error>?
    /// In a request to the copy, the connection that runs it. Before it exists, canceling only
    /// marks the request.
    @ObservationIgnored fileprivate weak var copy: PGConnection?
    @ObservationIgnored fileprivate var canceled = false
}

/// The app's PostgreSQL as the screens see it: starts the server, holds the connections and
/// separates the database in use (`store`) from the graders' database (`store_grading`).
@MainActor
@Observable
final class DatabaseService {
    enum Status: Equatable {
        case starting(step: String, fraction: Double)
        case ready
        case failed(String)
    }

    private(set) var status: Status
    private(set) var version = "18"
    /// Only for status and error messages: the databases are the same in both languages.
    var language: AppLanguage
    /// Chapters whose setup failed while building the template database.
    private(set) var setupFailures: [String: String] = [:]
    /// How many runs are in progress on the database in use, for the toolbar indicator.
    private(set) var busy = 0
    /// Goes up on each restore of the store database: screens with data read from it reload.
    private(set) var generation = 0
    /// From the last failure, when something needs installing: what to paste into Terminal.
    private(set) var failureCommand: String?
    /// What the app undid so the course could open, until the learner closes the notice.
    var rescue: StoreDatabase.Rescue?

    private var info: DatabaseInfo
    private let makeServer: @Sendable () throws -> PostgresServer
    private var store: StoreDatabase?
    /// The Editor has its own session, like another psql window: in "Gravar", a SET or a SET
    /// SESSION CHARACTERISTICS applies to the following runs there, and not to the guide's cards.
    enum Session { case guide, editor }

    private var sandboxes: [Session: PGConnection] = [:]
    /// Who is using the store database (the first) and who is waiting for it.
    private var line: [QueryTicket] = []
    private var grader: PGConnection?
    /// Queued grading runs: each waits for the previous one and for the database swap that came after it.
    private(set) var gradingQueue: Task<Void, Never>?
    private var startEpoch = 0
    /// The restore in progress: until it finishes, the store database doesn't exist.
    private var resetting: Task<StoreDatabase.Preparation, any Error>?

    init(info: DatabaseInfo, language: AppLanguage = .en, server: @escaping @Sendable () throws -> PostgresServer = { try PostgresServer() }) {
        self.info = info
        makeServer = server
        self.language = language
        self.status = .starting(step: language.t("Starting PostgreSQL", "Iniciando o PostgreSQL"), fraction: 0)
    }

    /// A server that's already running with the databases ready, like the tests' one.
    init(ready store: StoreDatabase, language: AppLanguage = .en) {
        info = store.info
        self.store = store
        makeServer = { store.server }
        self.language = language
        status = .ready
    }

    var isReady: Bool { status == .ready }

    /// Restore also serves someone who can't get it open: as a last resort, it remakes the course
    /// server. Without PostgreSQL installed there is nothing to remake.
    var canReset: Bool { isReady || (hasFailed && store != nil) }

    /// The folder that this last case deletes.
    var dataFolder: String { ((store?.server.dataDirectory.path ?? "") as NSString).abbreviatingWithTildeInPath }

    var hasFailed: Bool {
        if case .failed = status { return true }
        return false
    }

    /// Why what depends on the database doesn't run yet: it's starting or didn't start.
    var notReadyText: String {
        hasFailed
            ? language.t("PostgreSQL is unavailable; the message at the bottom of the window says why.",
                         "O PostgreSQL está indisponível; a mensagem no rodapé da janela diz por quê.")
            : language.t("PostgreSQL is still starting up.", "O PostgreSQL ainda está iniciando.")
    }

    /// The status line at the top of the sidebar.
    var statusText: String {
        switch status {
        case .starting(_, let fraction):
            if fraction > 0 {
                return language.t("Starting… \(Int(fraction * 100))%", "Iniciando… \(Int(fraction * 100)) %")
            }
            return language.t("Starting…", "Iniciando…")
        case .ready:
            return language.t("PostgreSQL \(version) · ready", "PostgreSQL \(version) · pronto")
        case .failed:
            return language.t("PostgreSQL unavailable", "PostgreSQL indisponível")
        }
    }

    /// The launch and each return to the course. With the server ready the screen doesn't wait: the
    /// check runs behind, in the grading queue, because between one grading run and the next their
    /// database doesn't exist. What it can't use goes through startup.
    func ensureRunning() async {
        guard resetting == nil else { return }
        guard isReady, let store else { return await start() }
        let epoch = startEpoch, previous = gradingQueue
        let check = Task {
            await previous?.value
            let open = sandboxes.values.filter(\.isAlive).map(\.backendPID)
            return await Task.detached { store.answers(keeping: open) }.value
        }
        gradingQueue = Task { _ = await check.value }
        if await !check.value, startEpoch == epoch { await start() }
    }

    func start() async {
        startEpoch += 1
        let epoch = startEpoch
        let lang = language
        store = nil
        status = .starting(step: lang.t("Starting PostgreSQL", "Iniciando o PostgreSQL"), fraction: 0)
        let info = info, makeServer = makeServer
        do {
            let (store, version) = try await Task.detached {
                let server = try makeServer()
                return (StoreDatabase(server: server, info: info, language: lang), server.version)
            }.value
            guard startEpoch == epoch else { return }
            self.store = store
            self.version = version
            let report = report(epoch)
            try await opened(Task.detached { try store.prepare(progress: report) }.value, epoch)
        } catch {
            failed(error, epoch)
        }
    }

    private func report(_ epoch: Int) -> @Sendable (String, Double) -> Void {
        { [weak self] step, fraction in
            Task { @MainActor in
                guard let self, self.startEpoch == epoch, self.progressing else { return }
                self.status = .starting(step: step, fraction: fraction)
            }
        }
    }

    /// A step that arrives late must not overwrite the end.
    private var progressing: Bool {
        if case .starting = status { return true }
        return resetting != nil
    }

    private func opened(_ preparation: StoreDatabase.Preparation, _ epoch: Int) async throws {
        guard startEpoch == epoch else { return }
        setupFailures = preparation.failures
        sandboxes = [.guide: try await connect(StoreDatabase.name, purpose: "guide")]
        guard startEpoch == epoch else { return }
        rescue = preparation.rescue
        failureCommand = nil
        status = .ready
        generation += 1
    }

    private func failed(_ error: any Error, _ epoch: Int) {
        guard startEpoch == epoch else { return }
        failureCommand = (error as? PostgresServer.Failure)?.command
        status = .failed((error as? PGError)?.message ?? error.localizedDescription)
    }

    /// Stops the server when the app closes; the next launch starts it again in about a second.
    /// `pg_ctl stop -w` waits for the server to finish: it runs off the main thread, so the window
    /// doesn't freeze meanwhile, and the caller waits for it to end before the app quits.
    func shutdown() async {
        sandboxes = [:]
        grader = nil
        guard let server = store?.server else { return }
        await Task.detached { server.stop() }.value
    }

    /// Runs on the store database, on the connection the reading screens share.
    func run<T: Sendable>(_ body: @escaping @Sendable (PGConnection) throws -> T) async throws -> T {
        try await run(QueryTicket(), body)
    }

    /// With a `ticket`, the caller follows the wait and cancels only its own request.
    func run<T: Sendable>(_ ticket: QueryTicket, in session: Session = .guide, _ body: @escaping @Sendable (PGConnection) throws -> T) async throws -> T {
        busy += 1
        defer { busy -= 1 }
        try await waitTurn(ticket)
        defer { endTurn() }
        let c = try await sandbox(session)
        await keepWALRanges(in: StoreDatabase.name)
        return try await c.perform(body)
    }

    /// The LSNs that chapter 22 writes when preparing the database have to work whenever a script reads them.
    private func keepWALRanges(in database: String) async {
        guard let store, store.hasLostWALRanges(in: database) else { return }
        try? await Task.detached { try store.renewWALRanges(in: database) }.value
    }

    /// Interrupts whatever is running on the store database.
    func cancelRunning() {
        for connection in sandboxes.values { connection.cancel() }
    }

    /// Interrupts this request: what's running stops on the server, what's waiting leaves the queue.
    func cancel(_ ticket: QueryTicket?) {
        guard let ticket else { return }
        guard let i = line.firstIndex(where: { $0 === ticket }) else {
            ticket.canceled = true
            ticket.copy?.cancel()
            return
        }
        guard i > 0 else { return cancelRunning() }
        line.remove(at: i)
        ticket.waiting = false
        ticket.turn?.resume(throwing: canceledEarly)
        ticket.turn = nil
    }

    private var canceledEarly: PGError {
        PGError(code: PGError.canceledCode, message: language.t("Canceled before it ran.", "Interrompida antes de rodar."))
    }

    private func waitTurn(_ ticket: QueryTicket) async throws {
        line.append(ticket)
        guard line.count > 1 else { return }
        ticket.waiting = true
        try await withCheckedThrowingContinuation { ticket.turn = $0 }
    }

    private func endTurn() {
        line.removeFirst()
        guard let next = line.first else { return }
        next.waiting = false
        next.turn?.resume()
        next.turn = nil
    }

    /// Runs a grader on `store_grading`. After each grading run the database is swapped for a fresh
    /// copy of the template, in the background: the next run sees the original state, with the same
    /// estimates as the guide. Graders with several tests should run them in a single `variants`.
    /// It's also where, at the learner's request, a script that really writes runs: the store
    /// database doesn't change.
    func grade<T: Sendable>(_ ticket: QueryTicket? = nil, _ body: @escaping @Sendable (PGConnection) throws -> T) async throws -> T {
        let previous = gradingQueue
        let work = Task { @MainActor () async throws -> (Result<T, any Error>, ServerState) in
            await previous?.value
            let c = try await self.graderConnection()
            await self.keepWALRanges(in: StoreDatabase.gradingName)
            let before = try await c.perform { try ServerState($0) }
            if ticket?.canceled == true { throw self.canceledEarly }
            ticket?.copy = c
            // A request that fails halfway may also have left a role on the server.
            do { return (.success(try await c.perform(body)), before) } catch { return (.failure(error), before) }
        }
        gradingQueue = Task { @MainActor in
            let before = try? await work.value.1
            await self.renewGradingCopy(restoring: before)
        }
        return try await work.value.0.get()
    }

    /// A script undone at the end that asks for what only a real COMMIT gives, such as another
    /// isolation level or another transaction number, runs again on the copy, with its own
    /// transactions and not the app's.
    func withRealCommit(_ run: ScriptRun, _ ticket: QueryTicket, _ sql: String, searchPath: String, continueOnError: Bool = false, timeoutMs: Int? = 20_000) async throws -> ScriptRun {
        guard run.needsRealCommit else { return run }
        let copy = try await grade(ticket) { c in
            var run = try ScriptRunner.run(c, sql, searchPath: searchPath, mode: .rollback, continueOnError: continueOnError, timeoutMs: timeoutMs)
            run.inCopy = true
            return run
        }
        return copy.missesWhatExists(in: run) ? run : copy
    }

    /// Returns the store database and the server to the original state. Also works after a failure
    /// to open. If not even that works, the course is left without a server, and the status says
    /// why.
    func resetStore() async {
        guard let store else { return }
        startEpoch += 1
        let epoch = startEpoch
        // Whatever is running stops now; whoever is waiting in line only gets the connection once
        // the database is remade.
        cancelRunning()
        sandboxes = [:]
        grader?.cancel()
        grader = nil
        rescue = nil
        busy += 1
        defer { busy -= 1 }
        if !isReady { status = .starting(step: language.t("Resetting the store database", "Restaurando o banco store"), fraction: 0) }
        let report = report(epoch)
        // A grading run in progress will still swap its copy, and the server may be remade.
        let grading = gradingQueue
        let work = Task.detached {
            await grading?.value
            return try store.reset(progress: report)
        }
        resetting = work
        let result = await work.result
        resetting = nil
        do { try await opened(result.get(), epoch) } catch { failed(error, epoch) }
    }

    /// A connection just for the caller, for the concurrency lab's sessions.
    func openSession(_ name: String) async throws -> PGConnection {
        try await connect(StoreDatabase.name, purpose: name)
    }

    private func sandbox(_ session: Session) async throws -> PGConnection {
        _ = try? await resetting?.value
        if let c = sandboxes[session], c.isAlive { return c }
        let c = try await connect(StoreDatabase.name, purpose: session == .editor ? "editor" : "guide")
        sandboxes[session] = c
        return c
    }

    private func graderConnection() async throws -> PGConnection {
        if let c = grader, c.isAlive { return c }
        guard let store else { throw notReady }
        let purpose = language.t("grading", "correção")
        let c = try await Task.detached { try store.connectToGrade(purpose) }.value
        // Verificar has no stop button, and the answer can turn off statement_timeout.
        c.longestStatement = .seconds(60)
        grader = c
        return c
    }

    private func renewGradingCopy(restoring before: ServerState?) async {
        guard let store else { return }
        grader = nil
        try? await Task.detached { try store.renewGradingCopy(restoring: before) }.value
    }

    private var notReady: PGError { PGError(message: language.t("PostgreSQL is not ready yet.", "O PostgreSQL ainda não está pronto.")) }

    private func connect(_ database: String, purpose: String) async throws -> PGConnection {
        guard let store else { throw notReady }
        return try await Task.detached { try store.connect(purpose, database: database) }.value
    }
}
