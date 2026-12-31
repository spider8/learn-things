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
    let player = StepPlayer()
    /// Show wire sequence numbers instead of ISN-relative numbers.
    var absoluteSeq = false
    /// Frame clicked on the stage; when nil, the inspector shows the current step's frame.
    var pickedFrame: Int?
    /// Connection followed on the Sender screen, by client name.
    var traceClient: String?
    /// Sender view of each client connection, computed once per simulation.
    private(set) var traces: [String: SenderTrace] = [:]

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
        player.moved = { [weak self] in self?.pickedFrame = nil }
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

    /// The learner's pieces that can go into the network: the latest version of each one that
    /// passed all the tests. Editing a piece doesn't remove it from here; the new version goes in
    /// when it passes.
    var mine: [MinePiece] { progress.minePieces(books.flatMap(\.checkpoints)) }

    /// The pieces in `mine` that belong to the TCP stack: the only ones that run in the Challenges,
    /// without HTTP.
    var mineInTCP: [MinePiece] { progress.minePieces(books.flatMap(\.checkpoints).filter { $0.part == Part.tcp.rawValue }) }

    /// The checkpoints of `mine`, to say on screen which they are.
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

    /// Runs again if the learner's pieces changed, but only if the network has already run: whoever
    /// opens the screen later runs it with the current ones.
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
        player.stop()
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
        default:
            playback = nil
            problem = outcome.problem(lang)
        }
        player.restart(count: playback?.stepCount ?? 0)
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

    var step: Int { player.step }
    var playing: Bool { player.playing }
    var stepCount: Int { player.count }
    var atEnd: Bool { player.atEnd }

    /// Animation between steps: finishes before the next step at every speed.
    var stepAnimationDuration: Double { min(player.interval, StepPlayer.stepDuration) * 0.55 }

    func go(_ target: Int) { player.go(target) }

    func togglePlay() {
        guard playing || ready else { return }
        player.toggle()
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
