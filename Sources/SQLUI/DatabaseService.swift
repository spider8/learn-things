import Foundation
import LearnCore
import LearnUI
import Observation
import SQLCore

/// Um pedido ao banco store, que roda uma coisa de cada vez: o pedido
/// diz se já é a vez dele, e o Interromper de um cartão cancela só o dele.
@MainActor
@Observable
final class QueryTicket {
    fileprivate(set) var waiting = false
    @ObservationIgnored fileprivate var turn: CheckedContinuation<Void, any Error>?
    /// Num pedido à cópia, a conexão que o roda. Antes de ela existir, cancelar só marca o pedido.
    @ObservationIgnored fileprivate weak var copy: PGConnection?
    @ObservationIgnored fileprivate var canceled = false
}

/// O PostgreSQL do app visto pelas telas: sobe o servidor, guarda as conexões e separa o banco
/// de uso (`store`) do banco dos corretores (`store_grading`).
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
    /// Só para as mensagens de estado e de erro: os bancos são os mesmos nos dois idiomas.
    var language: AppLanguage
    /// Capítulos cujo setup falhou ao montar o banco modelo.
    private(set) var setupFailures: [String: String] = [:]
    /// Quantas execuções estão em andamento no banco de uso, para o indicador da barra.
    private(set) var busy = 0
    /// Sobe a cada restauração do banco store: telas com dados lidos dele recarregam.
    private(set) var generation = 0
    /// Da última falha, quando falta instalar algo: o que colar no Terminal.
    private(set) var failureCommand: String?
    /// O que o app desfez para o curso abrir, até o aluno fechar o aviso.
    var rescue: StoreDatabase.Rescue?

    private var info: DatabaseInfo
    private let makeServer: @Sendable () throws -> PostgresServer
    private var store: StoreDatabase?
    /// O Editor tem a sessão dele, como outra janela do psql: em "Gravar", um SET ou um SET SESSION CHARACTERISTICS
    /// vale nas execuções seguintes de lá, e não nos cartões do guia.
    enum Session { case guide, editor }

    private var sandboxes: [Session: PGConnection] = [:]
    /// Quem usa o banco store (o primeiro) e quem espera por ele.
    private var line: [QueryTicket] = []
    private var grader: PGConnection?
    /// Correções em fila: cada uma espera a anterior e a troca do banco que veio depois dela.
    private(set) var gradingQueue: Task<Void, Never>?
    private var startEpoch = 0
    /// A restauração em andamento: até ela acabar, o banco store não existe.
    private var resetting: Task<StoreDatabase.Preparation, any Error>?

    init(info: DatabaseInfo, language: AppLanguage = .en, server: @escaping @Sendable () throws -> PostgresServer = { try PostgresServer() }) {
        self.info = info
        makeServer = server
        self.language = language
        self.status = .starting(step: language.t("Starting PostgreSQL", "Iniciando o PostgreSQL"), fraction: 0)
    }

    /// Um servidor que já está no ar com os bancos prontos, como o dos testes.
    init(ready store: StoreDatabase, language: AppLanguage = .en) {
        info = store.info
        self.store = store
        makeServer = { store.server }
        self.language = language
        status = .ready
    }

    var isReady: Bool { status == .ready }

    /// Restaurar serve também a quem não consegue abrir: em último caso, refaz o servidor do curso. Sem o PostgreSQL
    /// instalado não há o que refazer.
    var canReset: Bool { isReady || (hasFailed && store != nil) }

    /// A pasta que esse último caso apaga.
    var dataFolder: String { ((store?.server.dataDirectory.path ?? "") as NSString).abbreviatingWithTildeInPath }

    var hasFailed: Bool {
        if case .failed = status { return true }
        return false
    }

    /// Por que o que depende do banco ainda não roda: ele está subindo ou não subiu.
    var notReadyText: String {
        hasFailed
            ? language.t("PostgreSQL is unavailable; the message at the bottom of the window says why.",
                         "O PostgreSQL está indisponível; a mensagem no rodapé da janela diz por quê.")
            : language.t("PostgreSQL is still starting up.", "O PostgreSQL ainda está iniciando.")
    }

    /// A linha de estado no topo da barra lateral.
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

    /// A abertura e cada volta ao curso. Com o servidor pronto a tela não espera: a conferência corre por trás, na fila
    /// das correções, porque entre uma e outra o banco delas não existe. O que ela não consegue usar passa pelo início.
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

    /// Um passo que chega atrasado não pode cobrir o fim.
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

    /// Para o servidor ao fechar o app; o próximo início o sobe de novo em cerca de um segundo.
    /// O `pg_ctl stop -w` espera o servidor terminar: roda fora da thread principal, para a
    /// janela não congelar enquanto isso, e quem chama espera o fim antes de o app sair.
    func shutdown() async {
        sandboxes = [:]
        grader = nil
        guard let server = store?.server else { return }
        await Task.detached { server.stop() }.value
    }

    /// Roda no banco store, na conexão que as telas de leitura dividem.
    func run<T: Sendable>(_ body: @escaping @Sendable (PGConnection) throws -> T) async throws -> T {
        try await run(QueryTicket(), body)
    }

    /// Com um `ticket`, quem pediu acompanha a espera e cancela só o próprio pedido.
    func run<T: Sendable>(_ ticket: QueryTicket, in session: Session = .guide, _ body: @escaping @Sendable (PGConnection) throws -> T) async throws -> T {
        busy += 1
        defer { busy -= 1 }
        try await waitTurn(ticket)
        defer { endTurn() }
        let c = try await sandbox(session)
        await keepWALRanges(in: StoreDatabase.name)
        return try await c.perform(body)
    }

    /// Os LSNs que o capítulo 22 grava ao preparar o banco têm de servir sempre que um script os leia.
    private func keepWALRanges(in database: String) async {
        guard let store, store.hasLostWALRanges(in: database) else { return }
        try? await Task.detached { try store.renewWALRanges(in: database) }.value
    }

    /// Interrompe o que estiver rodando no banco store.
    func cancelRunning() {
        for connection in sandboxes.values { connection.cancel() }
    }

    /// Interrompe este pedido: o que está rodando para no servidor, o que espera sai da fila.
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

    /// Roda um corretor em `store_grading`. Depois de cada correção o banco é trocado por uma
    /// cópia nova do modelo, em segundo plano: a próxima correção vê o estado original, com as
    /// mesmas estimativas do guia. Corretores com vários testes devem rodá-los num só `variants`.
    /// É também onde roda, a pedido do aluno, um script que grava de verdade: o banco store não muda.
    func grade<T: Sendable>(_ ticket: QueryTicket? = nil, _ body: @escaping @Sendable (PGConnection) throws -> T) async throws -> T {
        let previous = gradingQueue
        let work = Task { @MainActor () async throws -> (Result<T, any Error>, ServerState) in
            await previous?.value
            let c = try await self.graderConnection()
            await self.keepWALRanges(in: StoreDatabase.gradingName)
            let before = try await c.perform { try ServerState($0) }
            if ticket?.canceled == true { throw self.canceledEarly }
            ticket?.copy = c
            // Um pedido que falha no meio também pode ter deixado uma role no servidor.
            do { return (.success(try await c.perform(body)), before) } catch { return (.failure(error), before) }
        }
        gradingQueue = Task { @MainActor in
            let before = try? await work.value.1
            await self.renewGradingCopy(restoring: before)
        }
        return try await work.value.0.get()
    }

    /// Um script desfeito ao final que pede o que só um COMMIT de verdade dá, como outro nível de isolamento ou outro
    /// número de transação, roda de novo na cópia, com as transações dele e não a do app.
    func withRealCommit(_ run: ScriptRun, _ ticket: QueryTicket, _ sql: String, searchPath: String, continueOnError: Bool = false, timeoutMs: Int? = 20_000) async throws -> ScriptRun {
        guard run.needsRealCommit else { return run }
        let copy = try await grade(ticket) { c in
            var run = try ScriptRunner.run(c, sql, searchPath: searchPath, mode: .rollback, continueOnError: continueOnError, timeoutMs: timeoutMs)
            run.inCopy = true
            return run
        }
        return copy.missesWhatExists(in: run) ? run : copy
    }

    /// Volta o banco store e o servidor ao estado original. Serve também depois de uma falha ao abrir. Se nem isso
    /// der certo, o curso fica sem servidor, e o estado diz por quê.
    func resetStore() async {
        guard let store else { return }
        startEpoch += 1
        let epoch = startEpoch
        // O que estiver rodando para agora; quem espera na fila só ganha a conexão com o banco já refeito.
        cancelRunning()
        sandboxes = [:]
        grader?.cancel()
        grader = nil
        rescue = nil
        busy += 1
        defer { busy -= 1 }
        if !isReady { status = .starting(step: language.t("Resetting the store database", "Restaurando o banco store"), fraction: 0) }
        let report = report(epoch)
        // Uma correção em andamento ainda vai trocar a cópia dela, e o servidor pode ser refeito.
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

    /// Uma conexão só de quem pede, para as sessões do laboratório de concorrência.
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
        // Verificar não tem botão de interromper, e a resposta pode desligar o statement_timeout.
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
