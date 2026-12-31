import DatabaseCore
import Foundation
import LearnCore
import LearnUI
import Observation
import PieceCore
import PieceUI
import SwiftUI

/// The screens of the database course.
enum Route: Hashable {
    /// The Overview. The key is "welcome", as in the other courses: it is kept in the progress and
    /// in `-route`.
    case overview
    case pocket
    /// The Power failure lab: a recorded script, cut at any disk operation.
    case crash
    /// The Challenges: the whole database against a budget of pages read.
    case challenges
    /// Two processes: this engine and sqlite3 on the same file, with the -shm and the locks.
    case processes
    case checkpoint(String)
    case reading(String)

    var key: String {
        switch self {
        case .overview: "welcome"
        case .pocket: "pocket"
        case .crash: "crash"
        case .challenges: "challenges"
        case .processes: "processes"
        case .checkpoint(let id): Checkpoint.route(id)
        case .reading(let id): Reading.route(id)
        }
    }

    init?(key: String) {
        switch key {
        case "welcome": self = .overview
        case "pocket": self = .pocket
        case "crash": self = .crash
        case "challenges": self = .challenges
        case "processes": self = .processes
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

/// The checkpoints and readings of a part of the course.
struct PartContent {
    let part: DatabasePart
    let book: CheckpointBook
    let readings: [Reading]
}

/// The course's state: the engine, the checkpoints and readings of the four parts, the progress,
/// the language, and the open screen.
@MainActor
@Observable
final class CourseModel {
    let engine: PocketEngine
    private(set) var language: AppLanguage
    /// The parts in the order of `DatabasePart.allCases`: the file, the tree, the query, the crash,
    /// and what gets closer to SQLite.
    private(set) var contents: [PartContent]
    let progress: PieceProgressStore
    let study: CourseStudy
    let lab: PocketLab
    let crash: CrashLab
    let challenges: ChallengesLab
    let processes: ProcessesLab

    private let resources: URL
    private let sources: DatabaseSources
    private let isEphemeralProgress: Bool

    var route: Route {
        didSet { progress.lastRoute = route.key }
    }

    /// The piece chosen on the Overview map.
    var mapPiece = "varint"
    var readingJump: String?
    var confirmingReset = false

    @ObservationIgnored private var sessions: [String: CheckpointSession] = [:]

    func content(_ part: DatabasePart) -> PartContent {
        contents[DatabasePart.allCases.firstIndex(of: part)!]
    }

    var allReadings: [Reading] { contents.flatMap(\.readings) }

    func checkpoint(id: String) -> Checkpoint? {
        contents.lazy.compactMap { $0.book.checkpoint(id: id) }.first
    }

    func reading(id: String) -> Reading? {
        allReadings.first { $0.id == id }
    }

    func setLanguage(_ next: AppLanguage) {
        guard next != language, let loaded = try? Self.load(resources: resources, sources: sources, language: next) else { return }
        sessions.values.forEach { $0.cancelPending() }
        sessions.removeAll()
        language = next
        contents = loaded
        if !isEphemeralProgress {
            progress.switchFile(to: PieceProgressStore.defaultURL(for: .database, language: next), keeping: ["myPieces"])
            progress.lastRoute = route.key
            Task { if await confirmSolvedPieces() { await lab.refreshPieces() } }
        }
        lab.reload(language: next)
    }

    func resetProgress() {
        sessions.values.forEach { $0.cancelPending() }
        sessions.removeAll()
        route = .overview
        progress.resetAll()
        progress.flush()
        lab.reload(language: language)
        study.progressWasReset()
    }

    init(language initialLanguage: AppLanguage, route requested: String?, launch: LaunchOptions, study: CourseStudy,
         labStorage: URL? = nil, resources: URL = DatabaseSources.resourceDirectory) throws {
        let sources: DatabaseSources
        let loaded: [PartContent]
        do {
            sources = try DatabaseSources.load(from: resources)
            loaded = try Self.load(resources: resources, sources: sources, language: initialLanguage)
        } catch {
            throw CourseResourceError(resources, error)
        }
        self.resources = resources
        self.sources = sources
        self.language = initialLanguage
        self.study = study
        isEphemeralProgress = launch.test != nil
        let progress = launch.test == nil
            ? PieceProgressStore(url: PieceProgressStore.defaultURL(for: .database, language: initialLanguage), defaults: Self.progressDefaults)
            : PieceProgressStore(url: LearnResources.testProgressURL(for: .database), defaults: Self.progressDefaults)
        engine = PocketEngine(sources: sources)
        contents = loaded
        self.progress = progress
        lab = PocketLab(engine: engine, progress: progress, language: initialLanguage, launch: launch, storage: labStorage)
        crash = CrashLab(pocket: lab, launch: launch)
        challenges = ChallengesLab(pocket: lab, launch: launch)
        processes = ProcessesLab(pocket: lab, sources: sources, launch: launch)

        let saved = (requested ?? progress.lastRoute).flatMap(Route.init(key:))
        switch saved {
        case .checkpoint(let id) where !loaded.contains(where: { $0.book.checkpoint(id: id) != nil }): route = .overview
        case .reading(let id) where !loaded.contains(where: { $0.readings.contains { $0.id == id } }): route = .overview
        default: route = saved ?? .overview
        }
        lab.course = self
        if case .reading = route { readingJump = launch.anchor }
        if let test = launch.test { runAtLaunch(test) }
        Task { if await confirmSolvedPieces() { await lab.refreshPieces() } }
    }

    /// The lab remembers whether it is on the learner's pieces.
    static let progressDefaults: [String: JSONValue] = ["myPieces": .bool(false)]

    private static func load(resources: URL, sources: DatabaseSources, language: AppLanguage) throws -> [PartContent] {
        try DatabasePart.allCases.map { part in
            PartContent(part: part,
                        book: try CheckpointBook.load(from: resources, sources: sources, part: part, language: language),
                        readings: try Reading.loadAll(from: resources, part: part, language: language))
        }
    }

    /// `-test starter`, `-test solution`, or `-test <arquivo.ts>` on the command line. In the lab,
    /// `-test solution` turns on the learner's pieces with the solutions of all the checkpoints.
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
        case .pocket:
            if what == "solution" { useSolutions() }
        case .crash, .challenges, .processes:
            if what == "solution" { useSolutions() }
        case .overview, .reading:
            break
        }
    }

    /// `-test solution` outside a checkpoint: the solutions of all the checkpoints as the learner's
    /// pieces, and My pieces on.
    private func useSolutions() {
        installSolutions()
        lab.myPieces = true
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

    /// The part of the open checkpoint or reading.
    var currentPart: DatabasePart? {
        switch route {
        case .checkpoint: currentCheckpoint.flatMap { DatabasePart(rawValue: $0.part) }
        case .reading(let id): contents.first { $0.readings.contains { $0.id == id } }?.part
        default: nil
        }
    }
}

extension CourseModel: PieceCourse {
    var pieces: PieceRunner { engine.pieces }

    var parts: [PiecePart] {
        let lab = PieceAction(title: t("Open Pocket Database", "Abrir o Banco de bolso"), symbol: "cylinder.split.1x2") {
            self.route = .pocket
        }
        let powerFailure = PieceAction(title: t("Open Power Failure", "Abrir a Queda de energia"), symbol: "bolt.slash") {
            self.route = .crash
        }
        let twoProcesses = PieceAction(title: t("Open Two Processes", "Abrir Dois processos"), symbol: "square.on.square.dashed") {
            self.route = .processes
        }
        // Within a part, each reading talks about a lab: the panel shows the one of the open reading.
        let readingLabs = ["leitores": lab, "tipos": lab, "alter-esquema": lab]
        let openReadingLab = currentReading.flatMap { readingLabs[$0.id] }
        // The parts have no required order: the one that closes the course can be any of them.
        // `allCheckpoints` comes from this list, so the count comes from `contents`.
        let pieces = contents.flatMap(\.book.checkpoints)
        let whole = pieces.allSatisfy { progress.progress($0.id).solved }
        return contents.map { content in
            let (end, start, finished): (String, String, String) = switch content.part {
            case .file: (
                t("End of the chapters on the file. Now write the pieces, starting with the varint.",
                  "Fim dos capítulos do arquivo. Agora é escrever as peças, começando pela varint."),
                t("Start building", "Começar as peças"),
                t("Your file layer is complete: SQLite can read what it writes.", "A camada do arquivo está completa: o SQLite lê o que ela escreve."))
            case .tree: (
                t("End of the chapters on the tree. Now write the cursor.", "Fim dos capítulos da árvore. Agora é escrever o cursor."),
                t("Start building", "Começar a árvore"),
                t("Your tree is complete: tables and indexes in the Pocket Database can run on your pieces.",
                  "A árvore está completa: tabelas e índices do Banco de bolso já rodam nas suas peças."))
            case .query: (
                t("End of the chapters on the query. Now write the catalog.", "Fim dos capítulos da consulta. Agora é escrever o catálogo."),
                t("Start the query", "Começar a consulta"),
                t("Your query layer is complete: the Pocket Database plans and runs SQL with your pieces. Try the Challenges.",
                  "A camada de consulta está completa: o Banco de bolso planeja e roda SQL com as suas peças. Experimente os Desafios."))
            case .crash: (
                t("End of the chapters on the crash. Now write the log.", "Fim dos capítulos da queda. Agora é escrever o log."),
                t("Start the log", "Começar o log"),
                t("Part 4 is complete: with your log, the database survives a power cut. Try it in Power Failure.",
                  "A parte 4 está completa: com o seu log, o banco sobrevive a uma queda. Experimente na Queda de energia."))
            case .closer: (
                t("End of the chapters closer to SQLite. Now write the affinity, the ALTER TABLE and the -shm.",
                  "Fim dos capítulos mais perto do SQLite. Agora é escrever a afinidade, o ALTER TABLE e o -shm."),
                t("Start building", "Começar as peças"),
                t("Your database converts values the way SQLite does, your ALTER TABLE runs in the Pocket Database, and your -shm in Two Processes, beside sqlite3.",
                  "O seu banco converte valores como o SQLite, o seu ALTER TABLE roda no Banco de bolso, e o seu -shm em Dois processos, ao lado do sqlite3."))
            }
            let ending = whole ? t("The database is complete: all \(pieces.count) pieces are done. ", "O banco está completo: as \(pieces.count) peças estão prontas. ") + finished : finished
            return PiecePart(book: content.book, readings: content.readings, readingsTitle: content.part.title(language),
                             readingsEnd: end, startLabel: start, finished: ending, lab: openReadingLab ?? (content.part == .crash ? powerFailure : content.part == .closer ? twoProcesses : lab))
        }
    }

    func openCheckpoint(_ id: String) { route = .checkpoint(id) }
    func openReading(_ id: String) { route = .reading(id) }

    /// From the last part, only the `-shm` can be seen in Two processes: affinity and ALTER TABLE
    /// run in the Pocket database.
    func opensProcesses(_ checkpoint: Checkpoint) -> Bool { checkpoint.id == "shm" }

    func extraAction(for checkpoint: Checkpoint) -> PieceAction? {
        if opensProcesses(checkpoint) {
            return PieceAction(
                title: t("Try in lab", "Ver no laboratório"),
                menuTitle: t("Try in Two Processes", "Ver em Dois processos"),
                symbol: "square.on.square.dashed",
                help: t("Share the file with sqlite3 using your pieces", "Dividir o arquivo com o sqlite3 usando as suas peças")
            ) {
                self.lab.myPieces = true
                self.route = .processes
            }
        }
        if checkpoint.part == DatabasePart.crash.rawValue {
            return PieceAction(
                title: t("Try in lab", "Ver no laboratório"),
                menuTitle: t("Try in Power Failure", "Ver na Queda de energia"),
                symbol: "bolt.slash",
                help: t("Cut the power with your pieces", "Cortar a energia com as suas peças")
            ) {
                self.lab.myPieces = true
                self.route = .crash
            }
        }
        return PieceAction(
            title: t("Try in lab", "Ver no laboratório"),
            menuTitle: t("Try in Pocket Database", "Ver no Banco de bolso"),
            symbol: "cylinder.split.1x2",
            help: t("Run the Pocket Database with your pieces", "Rodar o Banco de bolso com as suas peças")
        ) {
            self.lab.myPieces = true
            self.route = .pocket
        }
    }

    /// The page from the inside, in the checkpoints that look at one page; the tree, in those of part 2.
    func picture(for checkpoint: Checkpoint, run: TestResult, step: Int, scale: CGFloat) -> StepPicture? {
        guard step < run.steps.count else { return nil }
        let current = run.steps[step]
        switch checkpoint.view {
        case "page":
            guard let mine = current.snap.flatMap(PageLayout.init) ?? current.ref.flatMap(PageLayout.init) else { return nil }
            let reference = current.ref.flatMap(PageLayout.init)
            return StepPicture(natural: 360 * min(scale, 1.4), wide: 560 * min(scale, 1.4)) { _ in
                AnyView(StepPagePicture(mine: mine, reference: reference))
            }
        case "tree":
            guard let mine = current.snap.flatMap(TreeBox.levels) ?? current.ref.flatMap(TreeBox.levels) else { return nil }
            let reference = current.ref.flatMap(TreeBox.levels)
            return StepPicture(natural: 360 * min(scale, 1.4), wide: 620 * min(scale, 1.4)) { _ in
                AnyView(StepTreePicture(mine: mine, reference: reference))
            }
        default:
            return nil
        }
    }

    var referenceNote: String {
        t(
            "The other pieces in the tests are the reference: only yours are swapped in.",
            "As outras peças nos testes são a referência: só as suas entram no lugar."
        )
    }
}

/// The page after the step, with the learner's piece and, below, the reference one when it differs.
private struct StepPagePicture: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let mine: PageLayout
    let reference: PageLayout?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            caption(lang.t("Your page", "A sua página"))
            PageLayoutBar(layout: mine)
            if let reference, reference != mine {
                caption(lang.t("Reference", "Referência"))
                PageLayoutBar(layout: reference)
            }
        }
        .padding(.horizontal, 16)
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(Theme.label(10, scale: scale))
            .tracking(Theme.columnTracking)
            .foregroundStyle(Theme.tertiary)
    }
}

private struct StepTreePicture: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let mine: [[TreeBox]]
    let reference: [[TreeBox]]?

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            caption(lang.t("Your tree", "A sua árvore"))
            TreeLevels(levels: mine)
            if let reference, reference != mine {
                Divider().overlay(Theme.hairline)
                caption(lang.t("Reference", "Referência"))
                TreeLevels(levels: reference)
            }
        }
        .padding(.horizontal, 16)
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(Theme.label(10, scale: scale))
            .tracking(Theme.columnTracking)
            .foregroundStyle(Theme.tertiary)
    }
}
