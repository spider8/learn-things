import Foundation
import LearnCore
import LearnUI
import Observation
import SQLCore

/// Um pedido ao banco loja. As telas dividem uma conexão, que roda uma coisa de cada vez: o pedido
/// diz se já é a vez dele, e o Interromper de um cartão cancela só o dele.
@MainActor
@Observable
final class QueryTicket {
    fileprivate(set) var waiting = false
    @ObservationIgnored fileprivate var turn: CheckedContinuation<Void, any Error>?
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
    private var sandbox: PGConnection?
    /// Quem usa a conexão da loja (o primeiro) e quem espera por ela.
    private var line: [QueryTicket] = []
    private var grader: PGConnection?
    /// Correções em fila: cada uma espera a anterior e a troca do banco que veio depois dela.
    private var gradingQueue: Task<Void, Never>?
    private var startEpoch = 0

    init(info: DatabaseInfo, language: AppLanguage = .en) {
        self.info = info
        self.language = language
        self.status = .starting(step: language.t("Starting PostgreSQL", "Iniciando o PostgreSQL"), fraction: 0)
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
            sandbox = try await connect(StoreDatabase.name, purpose: "editor")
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
        sandbox = nil
        grader = nil
        guard let server = store?.server else { return }
        await Task.detached { server.stop() }.value
    }

    /// Roda no banco loja, na conexão compartilhada pelas telas de leitura e pelo editor.
    func run<T: Sendable>(_ body: @escaping @Sendable (PGConnection) throws -> T) async throws -> T {
        try await run(QueryTicket(), body)
    }

    /// Com um `ticket`, quem pediu acompanha a espera e cancela só o próprio pedido.
    func run<T: Sendable>(_ ticket: QueryTicket, _ body: @escaping @Sendable (PGConnection) throws -> T) async throws -> T {
        busy += 1
        defer { busy -= 1 }
        try await waitTurn(ticket)
        defer { endTurn() }
        return try await sandboxConnection().perform(body)
    }

    /// Interrompe o que estiver rodando no banco loja.
    func cancelRunning() {
        sandbox?.cancel()
    }

    /// Interrompe este pedido: o que está rodando para no servidor, o que espera sai da fila.
    func cancel(_ ticket: QueryTicket?) {
        guard let ticket, let i = line.firstIndex(where: { $0 === ticket }) else { return }
        guard i > 0 else { return cancelRunning() }
        line.remove(at: i)
        ticket.waiting = false
        ticket.turn?.resume(throwing: PGError(code: PGError.canceledCode, message: language.t(
            "Canceled before it ran.", "Interrompida antes de rodar.")))
        ticket.turn = nil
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
    func grade<T: Sendable>(_ body: @escaping @Sendable (PGConnection) throws -> T) async throws -> T {
        let previous = gradingQueue
        let work = Task { @MainActor () async throws -> T in
            await previous?.value
            let c = try await self.graderConnection()
            return try await c.perform(body)
        }
        gradingQueue = Task { @MainActor in
            _ = try? await work.value
            await self.renewGradingCopy()
        }
        return try await work.value
    }

    /// Volta o banco loja ao estado original (o modelo continua o mesmo).
    func resetStore() async throws {
        guard let store else { return }
        sandbox = nil
        busy += 1
        defer { busy -= 1 }
        try await Task.detached { try store.reset() }.value
        sandbox = try await connect(StoreDatabase.name, purpose: "editor")
        generation += 1
    }

    /// Uma conexão só de quem pede, para as sessões do laboratório de concorrência.
    func openSession(_ name: String) async throws -> PGConnection {
        try await connect(StoreDatabase.name, purpose: name)
    }

    private func sandboxConnection() async throws -> PGConnection {
        if let c = sandbox, c.isAlive { return c }
        let c = try await connect(StoreDatabase.name, purpose: "editor")
        sandbox = c
        return c
    }

    private func graderConnection() async throws -> PGConnection {
        if let c = grader, c.isAlive { return c }
        let c = try await connect(StoreDatabase.gradingName, purpose: language.t("grading", "correção"))
        grader = c
        return c
    }

    private func renewGradingCopy() async {
        guard let store else { return }
        grader = nil
        try? await Task.detached { try store.renewGradingCopy() }.value
    }

    private func connect(_ database: String, purpose: String) async throws -> PGConnection {
        guard let store else {
            throw PGError(message: language.t("PostgreSQL is not ready yet.", "O PostgreSQL ainda não está pronto."))
        }
        return try await Task.detached { try store.connect(purpose, database: database) }.value
    }
}
