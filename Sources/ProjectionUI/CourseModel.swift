import ProjectionCore
import Foundation
import LearnCore
import LearnUI
import Observation
import PieceCore
import PieceUI
import SwiftUI

/// The projection course's screens.
enum Route: Hashable {
    /// The Overview. The key is "welcome", as in the other courses: it is kept in the progress and
    /// in `-route`.
    case overview
    case checkpoint(String)
    case reading(String)
    /// The guided path: one stage per piece, with a bet, a calculation and a drawing.
    case guide
    /// The pocket projector.
    case pocket

    var key: String {
        switch self {
        case .overview: "welcome"
        case .guide: "guide"
        case .pocket: "pocket"
        case .checkpoint(let id): Checkpoint.route(id)
        case .reading(let id): Reading.route(id)
        }
    }

    init?(key: String) {
        switch key {
        case "welcome": self = .overview
        case "guide": self = .guide
        case "pocket": self = .pocket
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

extension ProjectionPart {
    func title(_ language: AppLanguage) -> String {
        switch self {
        case .tilt: language.t("Tilting the plane", "Inclinação do plano")
        case .volume: language.t("Seeing volume", "Enxergar volume")
        case .camera: language.t("Camera and perspective", "Câmera e perspectiva")
        case .board: language.t("The circuit board", "A placa")
        case .plane: language.t("A point on screen", "Um ponto na tela")
        }
    }

    var number: Int { (Self.allCases.firstIndex(of: self) ?? 0) + 1 }
}

/// The course state: the parts, the progress, the language, the open screen and the pocket projector.
@MainActor
@Observable
final class CourseModel {
    let engine: ProjectionEngine
    let reference: ProjectionEngine
    private(set) var language: AppLanguage
    /// Each part's checkpoints and readings, in the order of `ProjectionPart.allCases`.
    private(set) var books: [ProjectionPart: CheckpointBook]
    private(set) var readings: [ProjectionPart: [Reading]]
    private(set) var guide: Guide
    let progress: PieceProgressStore
    let study: CourseStudy
    let lab: PocketLab

    private let resources: URL
    private let sources: ProjectionSources
    private let isEphemeralProgress: Bool

    var route: Route {
        didSet { progress.lastRoute = route.key }
    }

    var readingJump: String?
    var confirmingReset = false
    /// The piece chosen on the Overview map.
    var mapPiece = "plane"

    @ObservationIgnored private var sessions: [String: CheckpointSession] = [:]

    func book(_ part: ProjectionPart) -> CheckpointBook { books[part]! }
    func readings(_ part: ProjectionPart) -> [Reading] { readings[part] ?? [] }

    var allReadings: [Reading] { ProjectionPart.allCases.flatMap { readings($0) } }

    func checkpoint(id: String) -> Checkpoint? {
        ProjectionPart.allCases.lazy.compactMap { self.book($0).checkpoint(id: id) }.first
    }

    func reading(id: String) -> Reading? {
        allReadings.first { $0.id == id }
    }

    /// The open screen's part, for the path in the toolbar.
    var currentPart: ProjectionPart? {
        switch route {
        case .checkpoint: currentCheckpoint.flatMap { ProjectionPart(rawValue: $0.part) }
        case .reading(let id): ProjectionPart.allCases.first { part in readings(part).contains { $0.id == id } }
        case .overview, .guide, .pocket: nil
        }
    }

    /// The learner's pieces that go into the projector: the last approved version of each, minus
    /// the ones they sent back to the reference.
    var labPieces: [MinePiece] { minePieces.filter { !lab.forced.contains($0.file.name) } }

    func pieces(for scene: LabScene) -> [MinePiece] {
        labPieces.filter { (checkpoint(id: $0.file.name)?.number ?? Int.max) <= scene.step }
    }

    func setLanguage(_ next: AppLanguage) {
        guard next != language, let content = try? Content(resources: resources, sources: sources, language: next) else { return }
        sessions.values.forEach { $0.cancelPending() }
        sessions.removeAll()
        language = next
        books = content.books
        readings = content.readings
        guide = content.guide
        lab.save(to: progress)
        if !isEphemeralProgress {
            progress.switchFile(to: PieceProgressStore.defaultURL(for: .projection, language: next))
            progress.lastRoute = route.key
            // The scene has no language: the current one applies to both files.
            lab.save(to: progress)
            Task { await confirmSolvedPieces() }
        }
    }

    func resetProgress() {
        sessions.values.forEach { $0.cancelPending() }
        sessions.removeAll()
        route = .overview
        progress.resetAll()
        progress.flush()
        study.progressWasReset()
        lab.reset()
    }

    init(language initialLanguage: AppLanguage, route requested: String?, launch: LaunchOptions, study: CourseStudy,
         resources: URL = ProjectionSources.resourceDirectory) throws {
        let sources: ProjectionSources
        let content: Content
        do {
            sources = try ProjectionSources.load(from: resources)
            content = try Content(resources: resources, sources: sources, language: initialLanguage)
        } catch {
            throw CourseResourceError(resources, error)
        }
        self.resources = resources
        self.sources = sources
        self.language = initialLanguage
        self.study = study
        isEphemeralProgress = launch.test != nil
        let progress = launch.test == nil
            ? PieceProgressStore(url: PieceProgressStore.defaultURL(for: .projection, language: initialLanguage), defaults: Self.progressDefaults)
            : PieceProgressStore(url: LearnResources.testProgressURL(for: .projection), defaults: Self.progressDefaults)
        self.progress = progress
        engine = ProjectionEngine(sources: sources)
        reference = ProjectionEngine(sources: sources)
        lab = PocketLab()
        books = content.books
        readings = content.readings
        guide = content.guide

        let saved = (requested ?? progress.lastRoute).flatMap(Route.init(key:))
        let ids = Set(content.books.values.flatMap { $0.checkpoints.map(\.id) })
        let chapters = Set(content.readings.values.flatMap { $0.map(\.id) })
        switch saved {
        case .checkpoint(let id) where !ids.contains(id): route = .overview
        case .reading(let id) where !chapters.contains(id): route = .overview
        default: route = saved ?? .overview
        }
        if case .reading = route { readingJump = launch.anchor }
        lab.load(from: progress)
        // `-view 9` opens the guided path at that stage; with `-step 3`, at stage 3 of the globe.
        if let view = launch.view, let step = Int(view), (1...13).contains(step) {
            lab.go(to: step)
            if route == .overview { route = .guide }
            if step == 10, let stage = launch.step, (1...4).contains(stage) {
                lab.enterGlobe()
                lab.guided.globe.stage = stage
            }
        }
        if let test = launch.test { runAtLaunch(test) }
        Task { await confirmSolvedPieces() }
    }

    static let progressDefaults: [String: JSONValue] = [:]

    private struct Content {
        let books: [ProjectionPart: CheckpointBook]
        let readings: [ProjectionPart: [Reading]]
        let guide: Guide

        init(resources: URL, sources: ProjectionSources, language: AppLanguage) throws {
            var books: [ProjectionPart: CheckpointBook] = [:]
            var readings: [ProjectionPart: [Reading]] = [:]
            for part in ProjectionPart.allCases {
                books[part] = try CheckpointBook.load(from: resources, sources: sources, part: part, language: language)
                readings[part] = try Reading.loadAll(from: resources, part: part, language: language)
            }
            self.books = books
            self.readings = readings
            guide = try Guide.load(from: resources, language: language)
        }
    }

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
        case .pocket, .guide, .overview:
            // `-test solution` in the projector: the solutions go in as the learner's pieces, in use.
            if what == "solution" { installSolutions() }
        case .reading:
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
}

extension CourseModel: PieceCourse {
    var pieces: PieceRunner { engine.pieces }

    var parts: [PiecePart] {
        let lab = PieceAction(title: t("Open Pocket Projector", "Abrir o Projetor de bolso"), symbol: "cube") {
            self.route = .pocket
        }
        return ProjectionPart.allCases.map { part in
            PiecePart(
                book: book(part), readings: readings(part),
                readingsTitle: part.title(language),
                readingsEnd: t("Test your prediction in the guided path, then write the functions.", "Confira sua previsão no percurso guiado e escreva as funções."),
                startLabel: t("Start building", "Começar as peças"),
                finished: t("Try your pieces in the projector.", "Experimente suas peças no projetor."),
                lab: lab
            )
        }
    }

    /// Each reading cites a stage of the guided path, and the shortcut opens that one. The two
    /// without a stage (the depth buffer and homogeneous coordinates) stay with the projector.
    func practice(for reading: Reading) -> PieceAction? {
        if reading.id == "globe" {
            return PieceAction(title: t("Open From map to globe", "Abrir Do mapa ao globo"), symbol: "globe") {
                self.lab.go(to: 10)
                self.lab.enterGlobe()
                self.route = .guide
            }
        }
        let step = reading.id == "see-rotation" ? 10 : allCheckpoints.first { $0.chapter == reading.id }?.number
        guard let step else { return part(of: reading)?.lab }
        return PieceAction(title: t("Open step \(step) of the guided path", "Abrir a etapa \(step) do percurso guiado"), symbol: "cube") {
            self.lab.go(to: step)
            self.route = .guide
        }
    }

    func openCheckpoint(_ id: String) { route = .checkpoint(id) }
    func openReading(_ id: String) { route = .reading(id) }

    func extraAction(for checkpoint: Checkpoint) -> PieceAction? {
        PieceAction(title: t("Experiment", "Experimentar"), symbol: "cube") {
            self.lab.go(to: checkpoint.number)
            self.route = .guide
        }
    }

    /// In the isometric tests, the chosen step becomes a drawing: the arrows of the requested
    /// point, where the sum ends and where the learner's piece put the point.
    func picture(for checkpoint: Checkpoint, run: TestResult, step: Int, scale: CGFloat) -> StepPicture? {
        guard checkpoint.id == "iso", run.steps.indices.contains(step),
              let seen = IsoPicture.seen(run.steps[step].snap) else { return nil }
        let (point, actual) = (seen.point, run.steps[step].ok ? nil : seen.value)
        let language = language
        return StepPicture(natural: 240, wide: 320) { width in
            AnyView(IsoPicture(point: point, actual: actual, language: language, width: width))
        }
    }

    var referenceNote: String {
        t(
            "The other pieces in the tests are the reference: only yours are swapped in.",
            "As outras peças nos testes são a referência: só as suas entram no lugar."
        )
    }
}
