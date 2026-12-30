import Foundation
import LearnCore
import LearnUI
import Observation
import SQLCore

/// Um pedido ao banco loja, que roda uma coisa de cada vez: o pedido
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
/// de uso (`loja`) do banco dos corretores (`loja_correcao`).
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
    /// Sobe a cada restauração do banco loja: telas com dados lidos dele recarregam.
    private(set) var generation = 0
    /// Da última falha, quando falta instalar algo: o que colar no Terminal.
    private(set) var failureCommand: String?

    private var info: DatabaseInfo
    private var store: StoreDatabase?
    /// O Editor tem a sessão dele, como outra janela do psql: em "Gravar", um SET ou um SET SESSION CHARACTERISTICS
    /// vale nas execuções seguintes de lá, e não nos cartões do guia.
    enum Session { case guide, editor }

    private var sandboxes: [Session: PGConnection] = [:]
    /// Quem usa o banco loja (o primeiro) e quem espera por ele.
    private var line: [QueryTicket] = []
    private var grader: PGConnection?
    /// Correções em fila: cada uma espera a anterior e a troca do banco que veio depois dela.
    private var gradingQueue: Task<Void, Never>?
    private var startEpoch = 0
    /// A restauração em andamento: até ela acabar, o banco loja não existe.
    private var resetting: Task<Void, any Error>?

    init(info: DatabaseInfo, language: AppLanguage = .en) {
        self.info = info
        self.language = language
        self.status = .starting(step: language.t("Starting PostgreSQL", "Iniciando o PostgreSQL"), fraction: 0)
    }

    /// Um servidor que já está no ar com os bancos prontos, como o dos testes.
    init(ready store: StoreDatabase, language: AppLanguage = .en) {
        info = store.info
        self.store = store
        self.language = language
        status = .ready
    }

    var isReady: Bool { status == .ready }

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

    func start() async {
        startEpoch += 1
        let epoch = startEpoch
        let lang = language
        status = .starting(step: lang.t("Starting PostgreSQL", "Iniciando o PostgreSQL"), fraction: 0)
        let info = info
        let report: @Sendable (String, Double) -> Void = { [weak self] step, fraction in
            Task { @MainActor in
                guard let self, self.startEpoch == epoch, case .starting = self.status else { return }
                self.status = .starting(step: step, fraction: fraction)
            }
        }
        do {
            let (store, failures, version) = try await Task.detached {
                let server = try PostgresServer()
                let store = StoreDatabase(server: server, info: info, language: lang)
                let failures = try store.prepare(progress: report)
                return (store, failures, server.version)
            }.value
            guard startEpoch == epoch else { return }
            self.store = store
            self.version = version
            setupFailures = failures
            sandboxes = [.guide: try await connect(StoreDatabase.name, purpose: "guide")]
            guard startEpoch == epoch else { return }
            status = .ready
            generation += 1
        } catch {
            guard startEpoch == epoch else { return }
            let failure = error as? PostgresServer.Failure
            failureCommand = failure?.command
            status = .failed(error.localizedDescription)
        }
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

    /// Roda no banco loja, na conexão que as telas de leitura dividem.
    func run<T: Sendable>(_ body: @escaping @Sendable (PGConnection) throws -> T) async throws -> T {
        try await run(QueryTicket(), body)
    }

    /// Com um `ticket`, quem pediu acompanha a espera e cancela só o próprio pedido.
    func run<T: Sendable>(_ ticket: QueryTicket, in session: Session = .guide, _ body: @escaping @Sendable (PGConnection) throws -> T) async throws -> T {
        busy += 1
        defer { busy -= 1 }
        try await waitTurn(ticket)
        defer { endTurn() }
        return try await sandbox(session).perform(body)
    }

    /// Interrompe o que estiver rodando no banco loja.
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

    /// Roda um corretor em `loja_correcao`. Depois de cada correção o banco é trocado por uma
    /// cópia nova do modelo, em segundo plano: a próxima correção vê o estado original, com as
    /// mesmas estimativas do guia. Corretores com vários testes devem rodá-los num só `grade`.
    /// É também onde roda, a pedido do aluno, um script que grava de verdade: o banco loja não muda.
    func grade<T: Sendable>(_ ticket: QueryTicket? = nil, _ body: @escaping @Sendable (PGConnection) throws -> T) async throws -> T {
        let previous = gradingQueue
        let work = Task { @MainActor () async throws -> (Result<T, any Error>, ServerState) in
            await previous?.value
            let c = try await self.graderConnection()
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

    /// Volta o banco loja ao estado original (o modelo continua o mesmo).
    func resetStore() async throws {
        guard let store else { return }
        // O que estiver rodando para agora; quem espera na fila só ganha a conexão com o banco já refeito.
        cancelRunning()
        sandboxes = [:]
        grader = nil
        busy += 1
        defer { busy -= 1 }
        let work = Task.detached { try store.reset() }
        resetting = work
        defer { resetting = nil }
        try await work.value
        sandboxes[.guide] = try await connect(StoreDatabase.name, purpose: "guide")
        generation += 1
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
