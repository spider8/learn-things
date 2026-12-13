import Foundation
import LearnCore
import LearnUI
import Observation
import TCPCore

/// Screens of the app.
enum Route: Hashable {
    case welcome
    case network
    case sender
    case challenges
    case httpClient
    case checkpoint(String)
    case reading(String)

    /// How the screen is persisted in progress.
    var key: String {
        switch self {
        case .welcome: "welcome"
        case .network: "network"
        case .sender: "sender"
        case .challenges: "challenges"
        case .httpClient: "http-client"
        case .checkpoint(let id): "checkpoint:" + id
        case .reading(let id): "reading:" + id
        }
    }

    init?(key: String) {
        switch key {
        case "welcome": self = .welcome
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

/// Shared application state: engine runner, checkpoints, readings, progress, language, and current route.
@MainActor
@Observable
final class AppModel {
    let runner: NetworkRunner
    private(set) var language: AppLanguage
    /// The TCP/IP stack checkpoints (CS 144).
    private(set) var book: CheckpointBook
    /// The Fundamentals chapters.
    private(set) var readings: [Reading]
    /// The HTTP from scratch part: its checkpoints and chapters.
    private(set) var httpBook: CheckpointBook
    private(set) var httpReadings: [Reading]
    let progress: ProgressStore
    let lab: NetworkLab
    let challenges: ChallengeBoard
    let httpLab: HTTPLab

    private let resources: URL
    private let sources: StackSources
    private let isEphemeralProgress: Bool

    var route: Route {
        didSet { progress.lastRoute = route.key }
    }

    /// Selected piece in the Welcome stack map, by checkpoint id.
    var mapPiece = "bytestream"

    /// Heading selected in a chapter's inspector; ReadingView scrolls to it.
    var readingJump: String?

    enum PieceStatus {
        /// Passed every test.
        case mine
        /// Student started editing, but not all tests pass yet.
        case building
        case reference
    }

    func t(_ en: String, _ pt: String) -> String {
        language.t(en, pt)
    }

    func status(_ checkpoint: Checkpoint) -> PieceStatus {
        let saved = progress.progress(checkpoint.id)
        if saved.solved { return .mine }
        if let code = saved.code, code != checkpoint.starter { return .building }
        return .reference
    }

    /// Next piece to build: the first one that hasn't passed all tests yet.
    var nextCheckpoint: Checkpoint? {
        book.checkpoints.first { !progress.progress($0.id).solved }
    }

    func book(for part: Part) -> CheckpointBook {
        part == .tcp ? book : httpBook
    }

    /// Every checkpoint of both parts: TCP first, then HTTP.
    var allCheckpoints: [Checkpoint] {
        book.checkpoints + httpBook.checkpoints
    }

    func checkpoint(id: String) -> Checkpoint? {
        book.checkpoint(id: id) ?? httpBook.checkpoint(id: id)
    }

    func reading(id: String) -> Reading? {
        (readings + httpReadings).first { $0.id == id }
    }

    /// The chapters of the part a chapter belongs to.
    func chapters(with reading: Reading) -> [Reading] {
        httpReadings.contains(reading) ? httpReadings : readings
    }

    /// Next HTTP piece to build.
    var nextHTTPCheckpoint: Checkpoint? {
        httpBook.checkpoints.first { !progress.progress($0.id).solved }
    }

    /// One session per checkpoint so test results survive switching screens.
    @ObservationIgnored private var sessions: [String: CheckpointSession] = [:]

    /// Confirmation dialog for resetting progress, triggered from the app menu.
    var confirmingReset = false

    /// Switches display language live, reloading checkpoints, readings, progress file, lab, and challenges.
    func setLanguage(_ next: AppLanguage) {
        guard next != language else { return }
        let newBook: CheckpointBook, newHTTPBook: CheckpointBook
        let newReadings: [Reading], newHTTPReadings: [Reading]
        do {
            newBook = try CheckpointBook.load(from: resources, sources: sources, language: next)
            newHTTPBook = try CheckpointBook.load(from: resources, sources: sources, part: .http, language: next)
            newReadings = try Reading.loadAll(from: resources, language: next)
            newHTTPReadings = try Reading.loadAll(from: resources, part: .http, language: next)
        } catch {
            return
        }

        sessions.values.forEach { $0.cancelPending() }
        sessions.removeAll()

        language = next
        book = newBook
        httpBook = newHTTPBook
        readings = newReadings
        httpReadings = newHTTPReadings

        if !isEphemeralProgress {
            progress.switchFile(to: ProgressStore.defaultURL(for: next))
            progress.lastRoute = route.key
        }

        lab.reload(books: [newBook, newHTTPBook], language: next)
        challenges.reload(language: next)
        httpLab.reload(language: next)
    }

    /// Resets the app to first-launch state for the active language.
    func resetProgress() {
        sessions.values.forEach { $0.cancelPending() }
        sessions.removeAll()
        route = .welcome
        progress.resetAll()
        challenges.forgetMine()
        httpLab.forget()
    }

    init(language initialLanguage: AppLanguage, route requested: String?, resources: URL = StackSources.resourceDirectory) {
        let sources: StackSources
        let book: CheckpointBook, httpBook: CheckpointBook
        let readings: [Reading], httpReadings: [Reading]
        do {
            sources = try StackSources.load(from: resources)
            book = try CheckpointBook.load(from: resources, sources: sources, language: initialLanguage)
            httpBook = try CheckpointBook.load(from: resources, sources: sources, part: .http, language: initialLanguage)
            readings = try Reading.loadAll(from: resources, language: initialLanguage)
            httpReadings = try Reading.loadAll(from: resources, part: .http, language: initialLanguage)
        } catch {
            fatalError("Missing app resources at \(resources.path): \(error)")
        }
        self.resources = resources
        self.sources = sources
        self.language = initialLanguage

        // With `-test`, progress goes to a temporary file so verification never touches student progress.
        let launchTest = UserDefaults.standard.string(forKey: "test")
        self.isEphemeralProgress = launchTest != nil
        let progress = launchTest == nil
            ? ProgressStore(url: ProgressStore.defaultURL(for: initialLanguage))
            : ProgressStore(url: FileManager.default.temporaryDirectory.appendingPathComponent("build-your-tcp-\(UUID().uuidString).json"))

        runner = NetworkRunner(sources: sources)
        self.book = book
        self.httpBook = httpBook
        self.readings = readings
        self.httpReadings = httpReadings
        self.progress = progress
        lab = NetworkLab(runner: runner, books: [book, httpBook], progress: progress, language: initialLanguage)
        challenges = ChallengeBoard(runner: runner, lab: lab, progress: progress, language: initialLanguage)
        httpLab = HTTPLab(runner: runner, lab: lab, language: initialLanguage)

        // `-route tcp/network` on the command line opens directly on a screen; otherwise the last visited one.
        let saved = (requested ?? progress.lastRoute).flatMap(Route.init(key:))
        switch saved {
        case .checkpoint(let id) where book.checkpoint(id: id) == nil && httpBook.checkpoint(id: id) == nil: route = .welcome
        case .reading(let id) where !(readings + httpReadings).contains(where: { $0.id == id }): route = .welcome
        default: route = saved ?? .welcome
        }
        if let launchTest { runAtLaunch(launchTest) }
    }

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
        case .network, .sender, .challenges, .httpClient:
            if what == "solution" {
                for checkpoint in allCheckpoints {
                    progress.update(checkpoint.id) { $0.code = checkpoint.solution }
                }
                lab.myPieces = true
            }
            if route == .challenges { Task { await challenges.runAll() } }
        case .welcome, .reading:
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

    /// Whether the current screen belongs to the HTTP part, for the breadcrumb.
    var inHTTPPart: Bool {
        switch route {
        case .httpClient: true
        case .checkpoint: currentCheckpoint?.part == .http
        case .reading(let id): httpReadings.contains { $0.id == id }
        default: false
        }
    }
}
