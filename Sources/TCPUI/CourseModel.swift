import Foundation
import LearnCore
import LearnUI
import Observation
import PieceCore
import PieceUI
import SwiftUI
import TCPCore

/// Screens of the TCP course.
enum Route: Hashable {
    /// Overview and stack map. Its key stays "welcome": saved in progress and used by `-route`.
    case overview
    case path
    case network
    case sender
    case challenges
    case httpClient
    case checkpoint(String)
    case reading(String)

    /// How the screen is persisted in progress.
    var key: String {
        switch self {
        case .overview: "welcome"
        case .path: "path"
        case .network: "network"
        case .sender: "sender"
        case .challenges: "challenges"
        case .httpClient: "http-client"
        case .checkpoint(let id): Checkpoint.route(id)
        case .reading(let id): Reading.route(id)
        }
    }

    init?(key: String) {
        switch key {
        case "welcome": self = .overview
        case "path": self = .path
        case "network": self = .network
        case "sender": self = .sender
        case "challenges": self = .challenges
        case "http-client": self = .httpClient
        default:
            if key.hasPrefix("checkpoint:") {
                self = .checkpoint(String(key.dropFirst("checkpoint:".count)))
            } else if key.hasPrefix("reading:") {
                self = .reading(String(key.dropFirst("reading:".count)))
            } else {
                return nil
            }
        }
    }
}

/// Shared course state: engine runner, checkpoints, readings, progress, language, and current route.
@MainActor
@Observable
final class CourseModel {
    let runner: NetworkRunner
    private(set) var language: AppLanguage
    private var books: [Part: CheckpointBook]
    private var chapters: [Part: [Reading]]
    /// The fixed paragraphs of the Overview, Challenges, and HTTP Client.
    private(set) var texts: ScreenTexts
    let progress: PieceProgressStore
    /// O diário de estudo: cada curso conta as dicas, as soluções abertas, os acertos e os erros.
    let study: CourseStudy
    let lab: NetworkLab
    let challenges: ChallengeBoard
    let httpLab: HTTPLab
    let pathLab: PathLab

    private let resources: URL
    private let sources: StackSources
    private let isEphemeralProgress: Bool

    var route: Route {
        didSet { progress.lastRoute = route.key }
    }

    /// Selected piece in the Overview stack map, by checkpoint id.
    var mapPiece = "bytestream"

    /// Heading to scroll the open reading to: from its inspector, `-anchor` or a search result.
    var readingJump: String?

    func book(_ part: Part) -> CheckpointBook { books[part] ?? CheckpointBook(checkpoints: []) }
    func readings(_ part: Part) -> [Reading] { chapters[part] ?? [] }

    /// The TCP/IP stack of CS 144.
    var book: CheckpointBook { book(.tcp) }
    /// The Fundamentals chapters.
    var readings: [Reading] { readings(.tcp) }

    func checkpoint(id: String) -> Checkpoint? {
        books.values.lazy.compactMap { $0.checkpoint(id: id) }.first
    }

    func reading(id: String) -> Reading? {
        chapters.values.joined().first { $0.id == id }
    }

    /// Where a part goes on: its first unread chapter, then its first unsolved piece.
    func resume(_ part: Part) -> Route? {
        if let chapter = readings(part).first(where: { !progress.isRead($0.id) }) { return .reading(chapter.id) }
        let pieces = book(part).checkpoints
        return (pieces.first { !progress.progress($0.id).solved } ?? pieces.first).map { .checkpoint($0.id) }
    }

    /// One session per checkpoint so test results survive switching screens.
    @ObservationIgnored private var sessions: [String: CheckpointSession] = [:]

    /// Confirmation dialog for resetting progress, triggered from the app menu.
    var confirmingReset = false

    /// Switches display language live, reloading checkpoints, readings, progress file, lab, and challenges.
    func setLanguage(_ next: AppLanguage) {
        guard next != language, let content = try? Content(resources: resources, sources: sources, language: next) else { return }

        sessions.values.forEach { $0.cancelPending() }
        sessions.removeAll()

        language = next
        books = content.books
        chapters = content.chapters
        texts = content.texts

        if !isEphemeralProgress {
            progress.switchFile(to: PieceProgressStore.defaultURL(for: .tcp, language: next), keeping: ["myPieces"])
            progress.lastRoute = route.key
            Task { if await confirmSolvedPieces() { await lab.refreshPieces() } }
        }

        lab.reload(books: content.networkBooks, scenarios: content.scenarios, challenges: content.challenges, language: next)
        challenges.reload(language: next)
        httpLab.reload(language: next)
        pathLab.reload(checkpoints: content.pathPieces, language: next)
    }

    /// Resets the course to first-launch state for the active language.
    func resetProgress() {
        sessions.values.forEach { $0.cancelPending() }
        sessions.removeAll()
        route = .overview
        progress.resetAll()
        challenges.forgetMine()
        httpLab.forget()
        progress.flush()
        study.progressWasReset()
    }

    init(language initialLanguage: AppLanguage, route requested: String?, launch: LaunchOptions, study: CourseStudy, resources: URL = StackSources.resourceDirectory) throws {
        let sources: StackSources
        let content: Content
        do {
            sources = try StackSources.load(from: resources)
            content = try Content(resources: resources, sources: sources, language: initialLanguage)
        } catch {
            throw CourseResourceError(resources, error)
        }
        self.resources = resources
        self.sources = sources
        self.language = initialLanguage
        self.study = study

        self.isEphemeralProgress = launch.test != nil
        let progress = launch.test == nil
            ? PieceProgressStore(url: PieceProgressStore.defaultURL(for: .tcp, language: initialLanguage), defaults: PieceProgressStore.tcpDefaults)
            : PieceProgressStore(url: LearnResources.testProgressURL(for: .tcp), defaults: PieceProgressStore.tcpDefaults)

        runner = NetworkRunner(sources: sources)
        books = content.books
        chapters = content.chapters
        texts = content.texts
        self.progress = progress
        lab = NetworkLab(runner: runner, books: content.networkBooks, scenarios: content.scenarios,
                         challenges: content.challenges, progress: progress, language: initialLanguage, launch: launch)
        challenges = ChallengeBoard(runner: runner, lab: lab, progress: progress, language: initialLanguage)
        httpLab = HTTPLab(runner: runner, lab: lab, language: initialLanguage, launch: launch)
        pathLab = PathLab(runner: runner, checkpoints: content.pathPieces, progress: progress, language: initialLanguage, launch: launch)

        // `-route tcp/network` on the command line opens directly on a screen; otherwise the last visited one.
        let saved = (requested ?? progress.lastRoute).flatMap(Route.init(key:))
        switch saved {
        case .checkpoint(let id) where !content.books.values.contains(where: { $0.checkpoint(id: id) != nil }): route = .overview
        case .reading(let id) where !content.chapters.values.joined().contains(where: { $0.id == id }): route = .overview
        default: route = saved ?? .overview
        }
        // `-anchor <título>` opens the reading already scrolled to that section.
        if case .reading = route { readingJump = launch.anchor }
        if let test = launch.test { runAtLaunch(test) }
        Task { if await confirmSolvedPieces() { await lab.refreshPieces() } }
    }

    /// Everything the course shows that depends on the language, read from `<lang>/`.
    private struct Content {
        let books: [Part: CheckpointBook]
        let chapters: [Part: [Reading]]
        let scenarios: [String: ScenarioText]
        let challenges: [Challenge]
        let texts: ScreenTexts

        init(resources: URL, sources: StackSources, language: AppLanguage) throws {
            func each<Value>(_ load: (Part) throws -> Value) rethrows -> [Part: Value] {
                try Dictionary(uniqueKeysWithValues: Part.allCases.map { ($0, try load($0)) })
            }
            books = try each { try CheckpointBook.load(from: resources, sources: sources, part: $0, language: language) }
            chapters = try each { try Reading.loadAll(from: resources, part: $0, language: language) }
            scenarios = try ScenarioText.loadAll(from: resources, language: language)
            challenges = try Challenge.loadAll(from: resources, language: language)
            texts = try ScreenTexts.load(from: resources, language: language)
        }

        /// The pieces the Pocket Network runs. Of the optional ones, only `CongestionControl`: headers are
        /// objects there, with no checksum, and `TCPSender` fixes its RTO.
        var networkBooks: [CheckpointBook] {
            [Part.tcp, .http].compactMap { books[$0] }
                + [CheckpointBook(checkpoints: books[.beyond]?.checkpoints.filter { $0.id == CourseModel.congestion } ?? [])]
        }

        /// The pieces the full path runs, from the bits to HTTP.
        var pathPieces: [Checkpoint] {
            Part.allCases.filter { $0 != .beyond }.flatMap { books[$0]?.checkpoints ?? [] }
        }
    }

    nonisolated static let congestion = "congestion"

    /// `-test starter`, `-test solution`, or `-test <file.ts>` on the command line.
    private func runAtLaunch(_ what: String) {
        switch route {
        case .checkpoint:
            guard let checkpoint = currentCheckpoint else { return }
            let session = session(checkpoint)
            switch what {
            case "starter": break
            case "solution": session.loadSolution()
            default: if let code = try? String(contentsOfFile: what, encoding: .utf8) { session.code = code }
            }
            session.runTests()
        case .path, .network, .sender, .challenges, .httpClient:
            if what == "solution" {
                installSolutions()
                lab.myPieces = true
            }
            if route == .challenges { Task { await challenges.runAll() } }
        case .overview, .reading:
            break
        }
    }

    func session(_ checkpoint: Checkpoint) -> CheckpointSession {
        if let open = sessions[checkpoint.id] { return open }
        let session = CheckpointSession(checkpoint: checkpoint, app: self)
        sessions[checkpoint.id] = session
        return session
    }

    var currentReading: Reading? {
        guard case .reading(let id) = route else { return nil }
        return reading(id: id)
    }

    var currentCheckpoint: Checkpoint? {
        guard case .checkpoint(let id) = route else { return nil }
        return checkpoint(id: id)
    }

    /// The part of the chapter or piece on screen, for the breadcrumb.
    var currentPart: Part? {
        switch route {
        case .checkpoint: currentCheckpoint.flatMap { Part(rawValue: $0.part) }
        case .reading(let id): Part.allCases.first { readings($0).contains { $0.id == id } }
        default: nil
        }
    }
}

extension CourseModel: PieceCourse {
    var pieces: PieceRunner { runner.pieces }

    /// From the cable up: the bits (a warm-up), the driver, the packets, the stack of CS 144, HTTP on top
    /// of it, and the optional pieces.
    var parts: [PiecePart] {
        [
            PiecePart(
                book: book(.bits), readings: readings(.bits),
                readingsTitle: Part.bits.chaptersTitle(language),
                readingsEnd: t(
                    "End of the warm-up chapters. Now practice, starting with hexadecimal.",
                    "Fim dos capítulos de aquecimento. Agora é praticar, começando pelo hexadecimal."
                ),
                startLabel: t("Start practicing", "Começar a praticar"),
                finished: t("The warm-up is complete. The driver is next.", "O aquecimento está completo. O próximo é o driver."),
                lab: pathAction(.ping),
                isOptional: true
            ),
            PiecePart(
                book: book(.driver), readings: readings(.driver),
                readingsTitle: Part.driver.chaptersTitle(language),
                readingsEnd: t(
                    "End of the driver chapters. Now write it, starting with the ring.",
                    "Fim dos capítulos do driver. Agora é escrevê-lo, começando pelo anel."
                ),
                startLabel: t("Start building", "Começar o driver"),
                finished: t("Your driver is complete. See it carry a page in the full path.", "O driver está completo. Veja-o levar uma página no caminho completo."),
                lab: pathAction(.burst)
            ),
            PiecePart(
                book: book(.wire), readings: readings(.wire),
                readingsTitle: Part.wire.chaptersTitle(language),
                readingsEnd: t(
                    "End of the chapters about packets. Now build them, starting with the checksum.",
                    "Fim dos capítulos sobre pacotes. Agora é montá-los, começando pelo checksum."
                ),
                startLabel: t("Start building", "Começar os pacotes"),
                finished: t("Your packets are complete. See them on the cable in the full path.", "Os pacotes estão completos. Veja-os no cabo no caminho completo."),
                lab: pathAction(.dns)
            ),
            PiecePart(
                book: book, readings: readings,
                readingsTitle: Part.tcp.chaptersTitle(language),
                readingsEnd: t(
                    "End of Fundamentals. Now build the stack, starting with the byte stream.",
                    "Fim dos Fundamentos. Agora é escrever a pilha, começando pela fila de bytes."
                ),
                startLabel: t("Start building", "Começar a pilha"),
                finished: t("Your stack is complete.", "A pilha está completa."),
                lab: PieceAction(title: t("Open Pocket Network", "Abrir a Rede de bolso"), symbol: "point.3.connected.trianglepath.dotted") {
                    self.route = .network
                }
            ),
            PiecePart(
                book: book(.http), readings: readings(.http),
                readingsTitle: Part.http.chaptersTitle(language),
                readingsEnd: t(
                    "End of the HTTP chapters. Now write the server, starting with the request line.",
                    "Fim dos capítulos do HTTP. Agora é escrever o servidor, começando pela linha de pedido."
                ),
                startLabel: t("Start building", "Começar o HTTP"),
                finished: t("Your HTTP server is complete. Try it in the HTTP Client.", "O servidor HTTP está completo. Experimente no Cliente HTTP."),
                lab: PieceAction(title: t("Open HTTP Client", "Abrir o Cliente HTTP"), symbol: "paperplane") {
                    self.route = .httpClient
                }
            ),
            PiecePart(
                book: book(.beyond), readings: [],
                readingsTitle: "", readingsEnd: "", startLabel: "",
                finished: t("The optional pieces are complete too.", "As peças opcionais também estão completas."),
                lab: PieceAction(title: t("Open Pocket Network", "Abrir a Rede de bolso"), symbol: "point.3.connected.trianglepath.dotted") {
                    self.openBottleneck()
                },
                isOptional: true
            ),
        ]
    }

    func openCheckpoint(_ id: String) { route = .checkpoint(id) }
    func openReading(_ id: String) { route = .reading(id) }

    private func pathAction(_ scenario: PathScenario) -> PieceAction {
        PieceAction(title: t("Open the Full Path", "Abrir o Caminho completo"), symbol: "cable.connector") {
            self.pathLab.scenario = scenario
            self.route = .path
        }
    }

    /// The scenario of the full path where a piece has the most to do.
    private static func pathScenario(for id: String) -> PathScenario {
        switch id {
        case "transmit": .book
        case "poll", "receive": .burst
        case "udp", "dns": .dns
        case "tcpbytes": .page
        default: .ping
        }
    }

    /// The scenario where the student's `CongestionControl` makes a difference.
    private func openBottleneck() {
        lab.choose(.gargalo)
        lab.myPieces = true
        route = .network
    }

    /// Every checkpoint that runs there opens the Pocket Network with the student's pieces turned on. The
    /// persistent connection does not: web still serves one request per connection there.
    func extraAction(for checkpoint: Checkpoint) -> PieceAction? {
        if [Part.bits, .driver, .wire].contains(where: { $0.rawValue == checkpoint.part }) {
            return PieceAction(
                title: t("View in the full path", "Ver no caminho completo"),
                menuTitle: t("View in the Full Path", "Ver no caminho completo"),
                symbol: "cable.connector",
                help: t("Run the full path with your pieces", "Rodar o caminho completo com as suas peças")
            ) {
                self.pathLab.scenario = Self.pathScenario(for: checkpoint.id)
                self.lab.myPieces = true
                self.route = .path
            }
        }
        let optional = checkpoint.part == Part.beyond.rawValue
        if checkpoint.id == "persistent" || (optional && checkpoint.id != Self.congestion) { return nil }
        return PieceAction(
            title: t("View in network", "Ver na rede"),
            menuTitle: t("View in Network", "Ver na rede"),
            symbol: "point.3.connected.trianglepath.dotted",
            help: t("Run the Pocket Network with your pieces", "Rodar a Rede de bolso com as suas peças")
        ) {
            if optional { return self.openBottleneck() }
            self.lab.myPieces = true
            self.route = .network
        }
    }

    /// The Reassembler tape, for the checkpoints that ask for it.
    func picture(for checkpoint: Checkpoint, run: TestResult, step: Int, scale: CGFloat) -> StepPicture? {
        guard checkpoint.showsTape else { return nil }
        return StepPicture(
            natural: TapeView.width(for: run, scale: scale),
            wide: TapeView.width(for: run, cell: 30, scale: scale)
        ) { width in
            AnyView(TapeView(run: run, upTo: step, width: width))
        }
    }

    var referenceNote: String {
        t(
            "The rest of the stack in tests uses the reference implementation: only your pieces are swapped in.",
            "O resto da pilha nos testes é a referência: só as suas peças entram no lugar."
        )
    }
}
