import Observation
import LearnCore
import LearnUI
import SwiftUI
import PieceCore
import PieceUI
import TCPCore

/// State for the Pocket Network: selected scenario, simulation playback, and current step.
@MainActor
@Observable
final class NetworkLab {
    enum Scenario: String, CaseIterable, Identifiable {
        case handshake, perda, janela, roteamento, gargalo
        case rajada = "desafio-rajada"
        case leitor = "desafio-leitor"
        case rush = "desafio-rush"
        case linkRuim = "desafio-perdas"
        case httpGet = "http-get"
        case httpPost = "http-post"
        case httpErrors = "http-errors"
        case httpChunked = "http-chunked"
        case httpBinary = "http-binary"
        case httpLong = "http-long"
        case httpBad = "http-bad"
        case httpCustom = "http-custom"

        /// Lesson scenarios shown in the Pocket Network picker. Others are challenges or HTTP.
        static let lessons: [Scenario] = [.handshake, .perda, .janela, .roteamento, .gargalo]

        /// Requests in the HTTP Client, in menu order.
        static let http: [Scenario] = [.httpGet, .httpPost, .httpErrors, .httpChunked, .httpBinary, .httpLong, .httpBad, .httpCustom]

        var id: String { rawValue }

        var isHTTP: Bool { Self.http.contains(self) }

        /// Not in the picker's lessons: shown after them while selected.
        var isExtra: Bool {
            !Self.lessons.contains(self)
        }
    }

    enum Speed: Double, CaseIterable, Identifiable {
        case slow = 0.5, normal = 1, fast = 2, faster = 4

        var id: Double { rawValue }
        func label(language: AppLanguage = .en) -> String {
            rawValue == 0.5 ? language.t("0.5×", "0,5×") : "\(Int(rawValue))×"
        }
    }

    /// Duration of one step during playback, in seconds, at 1× speed.
    static let stepDuration = 0.8

    private let runner: NetworkRunner
    /// The pieces the network can run: the HTTP ones run on web in the HTTP scenarios.
    private var books: [CheckpointBook]
    private let progress: PieceProgressStore
    private(set) var language: AppLanguage
    /// Title and summary of each scenario that is not a challenge, by id.
    private var texts: [String: ScenarioText]
    private(set) var challenges: [Challenge]
    private(set) var scenario: Scenario = .perda
    private(set) var playback: Playback?
    /// What prevented the simulation from running (infinite loop, compile error, engine failure).
    private(set) var problem: String?
    private(set) var step = 0
    private(set) var playing = false
    var speed: Speed = .normal
    /// Show wire sequence numbers instead of ISN-relative numbers.
    var absoluteSeq = false
    /// Frame clicked on the stage; when nil, the inspector shows the current step's frame.
    var pickedFrame: Int?
    /// Connection followed on the Sender screen, by client name.
    var traceClient: String?
    /// Sender view of each client connection, computed once per simulation.
    private(set) var traces: [String: SenderTrace] = [:]
    private var playTask: Task<Void, Never>?

    /// Counts completed runs: the event list scrolls to the current step when the events change.
    private(set) var runs = 0

    /// Cache key of the last completed simulation.
    private var loadedKey: String?
    /// Cache key of the simulation currently running.
    private var pendingKey: String?
    /// Step requested via CLI, applied on the first run.
    private var launchStep: Int?

    /// The raw request for the `http-custom` scenario, written in the HTTP Client.
    var customRequest = HTTPLab.defaultCustomRequest

    /// `-scenario roteamento -step 40` opens the lab on that scenario and 1-based step.
    init(runner: NetworkRunner, books: [CheckpointBook], scenarios: [String: ScenarioText], challenges: [Challenge],
         progress: PieceProgressStore, language: AppLanguage, launch: LaunchOptions) {
        self.runner = runner
        self.books = books
        self.texts = scenarios
        self.challenges = challenges
        self.progress = progress
        self.language = language
        if let scenario = launch.scenario.flatMap(Scenario.init(rawValue:)) {
            self.scenario = scenario
        }
        launchStep = launch.step.map { $0 - 1 }
    }

    /// Updates language, checkpoint definitions, and scenario texts after a live language switch.
    func reload(books: [CheckpointBook], scenarios: [String: ScenarioText], challenges: [Challenge], language: AppLanguage) {
        let currentStep = step
        let hadSimulation = playback != nil || problem != nil
        self.books = books
        self.texts = scenarios
        self.challenges = challenges
        self.language = language
        loadedKey = nil
        pendingKey = nil
        if hadSimulation {
            launchStep = currentStep
            Task { await loadIfStale() }
        }
    }

    // MARK: Scenario texts

    func challenge(_ scenario: Scenario) -> Challenge? {
        challenges.first { $0.id == scenario.rawValue }
    }

    func title(of scenario: Scenario) -> String {
        texts[scenario.rawValue]?.title ?? challenge(scenario)?.title ?? scenario.rawValue
    }

    func summary(of scenario: Scenario) -> String {
        if let text = texts[scenario.rawValue] { return text.summary }
        return language.t("Challenge: ", "Desafio: ") + (challenge(scenario)?.summary ?? "")
    }

    // MARK: Pieces

    /// Run the network with the student's pieces; the others remain the reference stack.
    var myPieces: Bool {
        get { progress.myPieces }
        set {
            progress.myPieces = newValue
            Task { await loadIfStale() }
        }
    }

    /// As peças do aluno que podem entrar na rede: a última versão de cada uma que passou em todos
    /// os testes. Mexer numa peça não a tira daqui; a versão nova entra quando passar.
    var mine: [MinePiece] { progress.minePieces(books.flatMap(\.checkpoints)) }

    /// As peças de `mine` que são da pilha TCP: as únicas que rodam nos Desafios, sem HTTP.
    var mineInTCP: [MinePiece] { progress.minePieces(books.flatMap(\.checkpoints).filter { $0.part == Part.tcp.rawValue }) }

    /// Os checkpoints de `mine`, para dizer na tela quais são.
    var passing: [Checkpoint] {
        books.flatMap(\.checkpoints).filter { $0.minePiece(progress.progress($0.id)) != nil }
    }

    /// Student files passed into the network.
    var files: [SourceFile] {
        guard myPieces else { return [] }
        return mine.map(\.file)
    }

    /// Whether the given piece running on the network is the student's.
    func isMine(_ piece: String) -> Bool {
        myPieces && mine.contains { $0.names.contains(piece) }
    }

    private var currentKey: String {
        language.rawValue + "|" + scenario.rawValue + "|" + (scenario == .httpCustom ? customRequest : "") + "|" + files.map { $0.name + ":" + String($0.code.hashValue) }.joined(separator: ",")
    }

    /// A run is currently in flight; what's on screen may be from the previous run.
    var loading: Bool { pendingKey != nil }

    /// Steps are available and belong to the current run.
    var ready: Bool { !loading && stepCount > 0 }

    /// Re-runs only if the scenario, language, or student code changed since the last run.
    /// Roda de novo se as peças do aluno mudaram, mas só se a rede já rodou: quem abre a tela depois
    /// a roda com as de agora.
    func refreshPieces() async {
        guard loadedKey != nil else { return }
        await loadIfStale()
    }

    func loadIfStale() async {
        let key = currentKey
        guard key != loadedKey, key != pendingKey else { return }
        await load()
    }

    private func load() async {
        stop()
        let key = currentKey
        let lang = language
        pendingKey = key
        let outcome = await runner.run(scenario: scenario.rawValue, files: files, language: lang,
                                       request: scenario == .httpCustom ? customRequest : nil)
        // Switching scenarios mid-run starts another; only the latest run updates the screen.
        guard pendingKey == key else { return }
        pendingKey = nil
        loadedKey = key
        switch outcome {
        case .finished(let simulation):
            playback = Playback(simulation)
            problem = nil
            traces = Dictionary(uniqueKeysWithValues: SenderTrace.clients(in: simulation).compactMap { client in
                SenderTrace(simulation, client: client).map { (client, $0) }
            })
        case .compileFailed(let error):
            playback = nil
            let place = error.line.map {
                lang.t("\(error.file).ts, line \($0)", "\(error.file).ts, linha \($0)")
            } ?? "\(error.file).ts"
            problem = "\(place): \(error.message)"
        case .timeout(let piece):
            playback = nil
            problem = NetworkRunner.timeoutMessage(piece: piece, language: lang) + " " + lang.t(
                "Switch to Reference to see the network run without your pieces.",
                "Troque para Referência para ver a rede rodar sem as suas peças."
            )
        case .failed(let message):
            playback = nil
            problem = message
        }
        step = 0
        pickedFrame = nil
        if let launchStep {
            go(launchStep)
            self.launchStep = nil
        }
        runs += 1
    }

    func choose(_ next: Scenario) {
        guard next != scenario else { return }
        scenario = next
        Task { await loadIfStale() }
    }

    // MARK: Steps

    var stepCount: Int { playback?.stepCount ?? 0 }
    var atEnd: Bool { step >= stepCount - 1 }

    /// Duration of one step at the chosen speed, in seconds.
    var stepInterval: Double { Self.stepDuration / speed.rawValue }

    /// Animation between steps: finishes before the next step at every speed.
    var stepAnimationDuration: Double { min(stepInterval, Self.stepDuration) * 0.55 }

    func go(_ target: Int) {
        guard stepCount > 0 else { return }
        step = min(max(target, 0), stepCount - 1)
        pickedFrame = nil
    }

    func togglePlay() {
        if playing {
            stop()
            return
        }
        guard ready else { return }
        if atEnd { go(0) }
        playing = true
        playTask = Task { [weak self] in
            while let self, self.playing, !self.atEnd {
                try? await Task.sleep(for: .seconds(self.stepInterval))
                guard !Task.isCancelled, self.playing else { return }
                self.go(self.step + 1)
            }
            self?.playing = false
        }
    }

    private func stop() {
        playing = false
        playTask?.cancel()
        playTask = nil
    }

    // MARK: Current step readings

    var simulation: Simulation? { playback?.simulation }

    var event: NetEvent? {
        guard let sim = simulation, sim.events.indices.contains(step) else { return nil }
        return sim.events[step]
    }

    var eventText: EventText? {
        guard let sim = simulation, let event else { return nil }
        return sim.text(for: event, language: language)
    }

    var clock: Int { event?.t ?? 0 }

    /// Frame displayed in the inspector.
    var frame: Frame? {
        guard let sim = simulation, let id = pickedFrame ?? event?.frame else { return nil }
        return sim.frames[id]
    }

    var connections: [ConnectionState] {
        guard let sim = simulation, let event else { return [] }
        return sim.connections(after: event)
    }

    /// Clients with a trackable connection, in scenario flow order.
    var traceClients: [String] {
        simulation.map(SenderTrace.clients(in:))?.filter { traces[$0] != nil } ?? []
    }

    var trace: SenderTrace? {
        if let traceClient, let trace = traces[traceClient] { return trace }
        return traceClients.first.flatMap { traces[$0] }
    }

    var packets: [Playback.Cluster] {
        playback.map { $0.clusters($0.packets(atStep: step)) } ?? []
    }
}
