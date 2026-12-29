import EditorCore
import Foundation
import LearnCore
import LearnUI
import Observation
import PieceCore
import PieceUI
import SwiftUI

/// As telas do curso do editor.
enum Route: Hashable {
    /// A Visão geral. A chave é "welcome", como nos outros cursos: fica no progresso e no `-route`.
    case overview
    /// O Editor de bolso.
    case pocket
    case checkpoint(String)
    case reading(String)

    var key: String {
        switch self {
        case .overview: "welcome"
        case .pocket: "pocket"
        case .checkpoint(let id): Checkpoint.route(id)
        case .reading(let id): Reading.route(id)
        }
    }

    init?(key: String) {
        switch key {
        case "welcome": self = .overview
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

extension EditorPart {
    func title(_ language: AppLanguage) -> String {
        switch self {
        case .text: language.t("The Text", "O texto")
        case .keys: language.t("Keys and Screen", "Teclas e tela")
        case .grammar: language.t("The Grammar", "A gramática")
        case .history: language.t("Undo and Repeat", "Desfazer e repetir")
        }
    }

    var number: Int { (Self.allCases.firstIndex(of: self) ?? 0) + 1 }

    var symbol: String {
        switch self {
        case .text: "text.alignleft"
        case .keys: "keyboard"
        case .grammar: "textformat.abc"
        case .history: "arrow.uturn.backward"
        }
    }
}

/// O estado do curso: as quatro partes, o progresso, o idioma, a tela aberta e o Editor de bolso.
@MainActor
@Observable
final class CourseModel {
    let engine: EditorEngine
    private(set) var language: AppLanguage
    /// Os checkpoints e as leituras de cada parte, na ordem de `EditorPart.allCases`.
    private(set) var books: [EditorPart: CheckpointBook]
    private(set) var readings: [EditorPart: [Reading]]
    let progress: PieceProgressStore
    let study: CourseStudy
    let lab: PocketLab

    private let resources: URL
    private let sources: EditorSources
    private let isEphemeralProgress: Bool

    var route: Route {
        didSet { progress.lastRoute = route.key }
    }

    /// A peça escolhida no mapa da Visão geral.
    var mapPiece = "lines"
    var readingJump: String?
    var confirmingReset = false

    @ObservationIgnored private var sessions: [String: CheckpointSession] = [:]

    func book(_ part: EditorPart) -> CheckpointBook { books[part]! }
    func readings(_ part: EditorPart) -> [Reading] { readings[part] ?? [] }

    var allReadings: [Reading] { EditorPart.allCases.flatMap { readings($0) } }

    func checkpoint(id: String) -> Checkpoint? {
        EditorPart.allCases.lazy.compactMap { self.book($0).checkpoint(id: id) }.first
    }

    func reading(id: String) -> Reading? {
        allReadings.first { $0.id == id }
    }

    /// A parte da tela aberta, para o caminho na barra.
    var currentPart: EditorPart? {
        switch route {
        case .checkpoint: currentCheckpoint.flatMap { EditorPart(rawValue: $0.part) }
        case .reading(let id): EditorPart.allCases.first { part in readings(part).contains { $0.id == id } }
        default: nil
        }
    }

    func setLanguage(_ next: AppLanguage) {
        guard next != language, let content = try? Content(resources: resources, sources: sources, language: next) else { return }
        sessions.values.forEach { $0.cancelPending() }
        sessions.removeAll()
        language = next
        books = content.books
        readings = content.readings
        if !isEphemeralProgress {
            progress.switchFile(to: PieceProgressStore.defaultURL(for: .editor, language: next))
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
        lab.progressWasReset()
        study.progressWasReset()
    }

    init(language initialLanguage: AppLanguage, route requested: String?, launch: LaunchOptions, study: CourseStudy,
         resources: URL = EditorSources.resourceDirectory) throws {
        let sources: EditorSources
        let content: Content
        do {
            sources = try EditorSources.load(from: resources)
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
            ? PieceProgressStore(url: PieceProgressStore.defaultURL(for: .editor, language: initialLanguage), defaults: Self.progressDefaults)
            : PieceProgressStore(url: LearnResources.testProgressURL(for: .editor), defaults: Self.progressDefaults)
        engine = EditorEngine(sources: sources)
        books = content.books
        readings = content.readings
        self.progress = progress
        lab = PocketLab(engine: engine, progress: progress, language: initialLanguage, launch: launch)

        let saved = (requested ?? progress.lastRoute).flatMap(Route.init(key:))
        let ids = Set(content.books.values.flatMap { $0.checkpoints.map(\.id) })
        let chapters = Set(content.readings.values.flatMap { $0.map(\.id) })
        switch saved {
        case .checkpoint(let id) where !ids.contains(id): route = .overview
        case .reading(let id) where !chapters.contains(id): route = .overview
        default: route = saved ?? .overview
        }
        lab.course = self
        if case .reading = route { readingJump = launch.anchor }
        if let test = launch.test { runAtLaunch(test) }
        Task { if await confirmSolvedPieces() { await lab.refreshPieces() } }
    }

    /// O laboratório lembra se está com as peças do aluno, que buffer usa e o texto que o `:w` gravou.
    static let progressDefaults: [String: JSONValue] = ["myPieces": .bool(false), "buffer": .string("pieces")]

    private struct Content {
        let books: [EditorPart: CheckpointBook]
        let readings: [EditorPart: [Reading]]

        init(resources: URL, sources: EditorSources, language: AppLanguage) throws {
            var books: [EditorPart: CheckpointBook] = [:]
            var readings: [EditorPart: [Reading]] = [:]
            for part in EditorPart.allCases {
                books[part] = try CheckpointBook.load(from: resources, sources: sources, part: part, language: language)
                readings[part] = try Reading.loadAll(from: resources, part: part, language: language)
            }
            self.books = books
            self.readings = readings
        }
    }

    /// `-test starter`, `-test solution` ou `-test <arquivo.ts>` na linha de comando. No
    /// laboratório, `-test solution` liga as peças do aluno com as soluções de todos os checkpoints.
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
            if what == "solution" {
                installSolutions()
                lab.myPieces = true
            }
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
}

extension CourseModel: PieceCourse {
    var pieces: PieceRunner { engine.pieces }

    var parts: [PiecePart] {
        let lab = PieceAction(title: t("Open Pocket Editor", "Abrir o Editor de bolso"), symbol: "character.cursor.ibeam") {
            self.route = .pocket
        }
        return EditorPart.allCases.map { part in
            PiecePart(
                book: book(part), readings: readings(part),
                readingsTitle: part.title(language),
                readingsEnd: partEnd(part),
                startLabel: t("Start building", "Começar as peças"),
                finished: partFinished(part),
                lab: lab
            )
        }
    }

    private func partEnd(_ part: EditorPart) -> String {
        let first = book(part).checkpoints.first?.title ?? ""
        return switch part {
        case .text: t("End of the chapters on the text. Now write the pieces, starting with \(first).",
                      "Fim dos capítulos sobre o texto. Agora é escrever as peças, começando por \(first).")
        case .keys: t("End of the chapters on keys and the screen. Now write \(first).",
                      "Fim dos capítulos sobre teclas e tela. Agora é escrever \(first).")
        case .grammar: t("End of the chapters on the grammar. Now write \(first).",
                         "Fim dos capítulos sobre a gramática. Agora é escrever \(first).")
        case .history: t("End of the chapters on undo and repeat. Now write \(first).",
                         "Fim dos capítulos sobre desfazer e repetir. Agora é escrever \(first).")
        }
    }

    private func partFinished(_ part: EditorPart) -> String {
        switch part {
        case .text: t("Your text layer is complete: the Pocket Editor can keep its text in your buffers.",
                      "A camada do texto está completa: o Editor de bolso pode guardar o texto nos seus buffers.")
        case .keys: t("Keys, cursor, Insert mode and the screen are yours. Try them in the Pocket Editor.",
                      "Teclas, cursor, modo Inserção e tela são seus. Experimente no Editor de bolso.")
        case .grammar: t("The grammar is complete: every operator works with every motion and text object.",
                         "A gramática está completa: todo operador funciona com todo movimento e objeto de texto.")
        case .history: editorFinished
        }
    }

    /// O fim da última parte. As partes anteriores podem ter peças por fazer, e o laboratório usa a
    /// referência no lugar delas.
    var editorFinished: String {
        // `allCheckpoints` sai de `parts`, que chama esta função.
        let all = EditorPart.allCases.flatMap { book($0).checkpoints }
        let own = Set(book(.history).checkpoints.map(\.id))
        let missing = all.filter { !own.contains($0.id) && !progress.progress($0.id).solved }
        guard let first = missing.first else {
            // O código é de cada idioma: as peças feitas no outro não entram em Minhas peças daqui.
            let elsewhere = ownership(of: all).elsewhere
            if elsewhere > 0 {
                return t("You solved all \(all.count) pieces, \(elsewhere) of them in Portuguese. They are saved in that language: switch the app back to use them.",
                         "Você resolveu as \(all.count) peças, \(elsewhere) delas em inglês. Elas estão guardadas naquele idioma: volte o idioma do app para usá-las.")
            }
            return t("The editor is yours. Turn on My pieces in the Pocket Editor and export the page.",
                     "O editor é seu. Ligue Minhas peças no Editor de bolso e exporte a página.")
        }
        let done = t("Undo and the dot are yours.", "O desfazer e o ponto são seus.")
        let left = missing.count == 1
            ? t("One of the \(all.count) pieces is still the reference: \(first.title).",
                "Uma das \(all.count) peças ainda é a de referência: \(first.title).")
            : t("\(missing.count) of the \(all.count) pieces are still the reference. The first is \(first.title).",
                "\(missing.count) das \(all.count) peças ainda são as de referência. A primeira é \(first.title).")
        return done + " " + left
    }

    func openCheckpoint(_ id: String) { route = .checkpoint(id) }
    func openReading(_ id: String) { route = .reading(id) }

    func extraAction(for checkpoint: Checkpoint) -> PieceAction? {
        PieceAction(
            title: t("Try in lab", "Ver no laboratório"),
            menuTitle: t("Try in Pocket Editor", "Ver no Editor de bolso"),
            symbol: "character.cursor.ibeam",
            help: t("Run the Pocket Editor with your pieces", "Rodar o Editor de bolso com as suas peças")
        ) {
            self.lab.myPieces = true
            self.route = .pocket
        }
    }

    /// A tela do editor depois do passo, nos checkpoints que olham a tela; o gap buffer e a piece
    /// table por dentro, nos da parte 1.
    /// A figura de um passo vem da forma da foto, não da tela do checkpoint: um teste do gap buffer
    /// também roda o editor inteiro, e o passo que diverge do Vim fotografa a tela.
    func picture(for checkpoint: Checkpoint, run: TestResult, step: Int, scale: CGFloat) -> StepPicture? {
        guard step < run.steps.count else { return nil }
        let current = run.steps[step]
        let factor = min(scale, 1.4)
        let snap = current.snap ?? current.ref
        if let mine = snap.flatMap(GapShot.init) {
            let reference = current.ref.flatMap(GapShot.init)
            return StepPicture(natural: 360 * factor, wide: 620 * factor) { _ in
                AnyView(StepComparison(mine: mine, reference: reference) { GapPicture(shot: $0) })
            }
        }
        if let mine = snap.flatMap(PiecesShot.init) {
            let reference = current.ref.flatMap(PiecesShot.init)
            return StepPicture(natural: 360 * factor, wide: 620 * factor) { _ in
                AnyView(StepComparison(mine: mine, reference: reference) { PiecesPicture(shot: $0) })
            }
        }
        if let mine = snap.flatMap(ScreenShot.init) {
            let reference = current.ref.flatMap(ScreenShot.init)
            return StepPicture(natural: 360 * factor, wide: 560 * factor) { _ in
                AnyView(StepComparison(mine: mine, reference: reference) { ScreenPicture(shot: $0) })
            }
        }
        return nil
    }

    var referenceNote: String {
        t(
            "The other pieces in the tests are the reference: only yours are swapped in.",
            "As outras peças nos testes são a referência: só as suas entram no lugar."
        )
    }
}
