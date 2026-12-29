import ProjectionCore
import Foundation
import LearnCore
import LearnUI
import Observation
import PieceCore
import PieceUI
import SwiftUI

/// As telas do curso de projeção.
enum Route: Hashable {
    /// A Visão geral. A chave é "welcome", como nos outros cursos: fica no progresso e no `-route`.
    case overview
    case checkpoint(String)
    case reading(String)
    /// O percurso guiado: uma etapa por peça, com aposta, conta e desenho.
    case guide
    /// O Projetor de bolso.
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

/// O estado do curso: as partes, o progresso, o idioma, a tela aberta e o Projetor de bolso.
@MainActor
@Observable
final class CourseModel {
    let engine: ProjectionEngine
    let reference: ProjectionEngine
    private(set) var language: AppLanguage
    /// Os checkpoints e as leituras de cada parte, na ordem de `ProjectionPart.allCases`.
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
    /// A peça escolhida no mapa da Visão geral.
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

    /// A parte da tela aberta, para o caminho na barra.
    var currentPart: ProjectionPart? {
        switch route {
        case .checkpoint: currentCheckpoint.flatMap { ProjectionPart(rawValue: $0.part) }
        case .reading(let id): ProjectionPart.allCases.first { part in readings(part).contains { $0.id == id } }
        case .overview, .guide, .pocket: nil
        }
    }

    /// As peças do aluno que entram no projetor: a última versão aprovada de cada uma, menos as
    /// que ele mandou voltar à referência.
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
        // Cada idioma tem o seu arquivo de progresso, e a cena do laboratório mora nele.
        lab.save(to: progress)
        if !isEphemeralProgress {
            progress.switchFile(to: PieceProgressStore.defaultURL(for: .projection, language: next))
            progress.lastRoute = route.key
            lab.load(from: progress)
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
        // `-view 9` abre o percurso guiado naquela etapa; com `-step 3`, no estágio 3 do globo.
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
            // `-test solution` no projetor: as soluções entram como peças do aluno, em uso.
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

    /// Cada leitura cita uma etapa do percurso guiado, e o atalho abre essa. As duas sem etapa
    /// (o buffer de profundidade e as coordenadas homogêneas) ficam com o projetor.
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

    /// Nos testes da isométrica, o passo escolhido vira um desenho: as setas do ponto pedido, onde
    /// a soma termina e onde a peça do aluno pôs o ponto.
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
