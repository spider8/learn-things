import BrowserCore
import Foundation
import LearnCore
import LearnUI
import Observation
import PieceCore
import PieceUI
import SwiftUI

/// The screens of the browser course.
enum Route: Hashable {
    /// The Overview. The key is "welcome", as in the other courses: it is kept in the progress and
    /// in `-route`.
    case overview
    case checkpoint(String)
    case reading(String)
    /// The pocket Browser.
    case pocket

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

extension BrowserPart {
    func title(_ language: AppLanguage) -> String {
        switch self {
        case .markup: language.t("From Text to Tree", "Do texto à árvore")
        case .style: language.t("From CSS to Style", "Do CSS ao estilo")
        case .layout: language.t("Boxes and Lines", "Caixas e linhas")
        case .pixels: language.t("Pixels and Clicks", "Pixels e cliques")
        }
    }

    var number: Int { (Self.allCases.firstIndex(of: self) ?? 0) + 1 }

    var symbol: String {
        switch self {
        case .markup: "chevron.left.forwardslash.chevron.right"
        case .style: "paintbrush"
        case .layout: "rectangle.split.1x2"
        case .pixels: "cursorarrow.click"
        }
    }
}

/// The course state: the parts, the progress, the language, the open screen and the pocket Browser.
@MainActor
@Observable
final class CourseModel {
    let engine: BrowserEngine
    private(set) var language: AppLanguage
    /// The checkpoints and readings of each part, in the order of `BrowserPart.allCases`.
    private(set) var books: [BrowserPart: CheckpointBook]
    private(set) var readings: [BrowserPart: [Reading]]
    let progress: PieceProgressStore
    let study: CourseStudy
    let lab: PocketLab

    private let resources: URL
    private let sources: BrowserSources
    private let isEphemeralProgress: Bool

    var route: Route {
        didSet { progress.lastRoute = route.key }
    }

    /// The piece chosen on the Overview map.
    var mapPiece = "tokenizer"
    var readingJump: String?
    var confirmingReset = false

    @ObservationIgnored private var sessions: [String: CheckpointSession] = [:]

    func book(_ part: BrowserPart) -> CheckpointBook { books[part]! }
    func readings(_ part: BrowserPart) -> [Reading] { readings[part] ?? [] }

    var allReadings: [Reading] { BrowserPart.allCases.flatMap { readings($0) } }

    func checkpoint(id: String) -> Checkpoint? {
        BrowserPart.allCases.lazy.compactMap { self.book($0).checkpoint(id: id) }.first
    }

    func reading(id: String) -> Reading? {
        allReadings.first { $0.id == id }
    }

    /// The open screen's part, for the path in the toolbar.
    var currentPart: BrowserPart? {
        switch route {
        case .checkpoint: currentCheckpoint.flatMap { BrowserPart(rawValue: $0.part) }
        case .reading(let id): BrowserPart.allCases.first { part in readings(part).contains { $0.id == id } }
        case .overview, .pocket: nil
        }
    }

    func setLanguage(_ next: AppLanguage) {
        guard next != language, let content = try? Content(resources: resources, sources: sources, language: next) else { return }
        sessions.values.forEach { $0.cancelPending() }
        sessions.removeAll()
        language = next
        books = content.books
        readings = content.readings
        lab.reload(language: next)
        if !isEphemeralProgress {
            progress.switchFile(to: PieceProgressStore.defaultURL(for: .browser, language: next), keeping: ["myPieces", "overlay", "url"])
            progress.lastRoute = route.key
            Task { if await confirmSolvedPieces() { await lab.refreshPieces() } }
        }
    }

    func resetProgress() {
        sessions.values.forEach { $0.cancelPending() }
        sessions.removeAll()
        route = .overview
        progress.resetAll()
        progress.flush()
        study.progressWasReset()
        lab.reload(language: language)
    }

    init(language initialLanguage: AppLanguage, route requested: String?, launch: LaunchOptions, study: CourseStudy,
         resources: URL = BrowserSources.resourceDirectory) throws {
        let sources: BrowserSources
        let content: Content
        do {
            sources = try BrowserSources.load(from: resources)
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
            ? PieceProgressStore(url: PieceProgressStore.defaultURL(for: .browser, language: initialLanguage), defaults: Self.progressDefaults)
            : PieceProgressStore(url: LearnResources.testProgressURL(for: .browser), defaults: Self.progressDefaults)
        self.progress = progress
        engine = BrowserEngine(sources: sources)
        lab = PocketLab(engine: engine, progress: progress, resources: resources, language: initialLanguage)
        books = content.books
        readings = content.readings

        let saved = (requested ?? progress.lastRoute).flatMap(Route.init(key:))
        let ids = Set(content.books.values.flatMap { $0.checkpoints.map(\.id) })
        let chapters = Set(content.readings.values.flatMap { $0.map(\.id) })
        switch saved {
        case .checkpoint(let id) where !ids.contains(id): route = .overview
        case .reading(let id) where !chapters.contains(id): route = .overview
        default: route = saved ?? .overview
        }
        if case .reading = route { readingJump = launch.anchor }
        lab.course = self
        // `-view style` opens the inspector on that tab; Style needs a chosen element.
        if let tab = launch.view.flatMap(PocketLab.Tab.init(rawValue:)) {
            lab.tab = tab
            if tab == .style { lab.selectAtLaunch = "h1" }
        }
        if let test = launch.test { runAtLaunch(test) }
        Task { if await confirmSolvedPieces() { await lab.refreshPieces() } }
    }

    /// The lab remembers whether it is using the learner's pieces and the last open address.
    static let progressDefaults: [String: JSONValue] = ["myPieces": .bool(false)]

    private struct Content {
        let books: [BrowserPart: CheckpointBook]
        let readings: [BrowserPart: [Reading]]

        init(resources: URL, sources: BrowserSources, language: AppLanguage) throws {
            var books: [BrowserPart: CheckpointBook] = [:]
            var readings: [BrowserPart: [Reading]] = [:]
            for part in BrowserPart.allCases {
                books[part] = try CheckpointBook.load(from: resources, sources: sources, part: part, language: language)
                readings[part] = try Reading.loadAll(from: resources, part: part, language: language)
            }
            self.books = books
            self.readings = readings
        }
    }

    /// The defect of `-test mistake`: a cascade that does not read `text-align`. On the torture
    /// page it misaligns only the centered and right-aligned text, without pushing the rest of the
    /// page, and the differences stay few and readable over both sides.
    nonisolated static let launchMistake = (
        checkpoint: "cascade",
        find: "if (align?.type === 'ident') style['text-align'] = align.value.toLowerCase() as Style['text-align'];",
        replace: "",
        address: "http://pocket.test/torture.html"
    )

    /// `-test starter`, `-test solution` or `-test <arquivo.ts>` on the command line. In the lab,
    /// `-test solution` turns on the learner's pieces with the solutions of all checkpoints, and
    /// `-test mistake` does the same with a defect in the cascade (`launchMistake`), opens the
    /// torture page and picks the first WebKit difference.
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
            guard what == "solution" || what == "mistake" else { return }
            installSolutions()
            if what == "mistake", let cascade = checkpoint(id: Self.launchMistake.checkpoint) {
                let mistaken = cascade.solution.replacingOccurrences(of: Self.launchMistake.find, with: Self.launchMistake.replace)
                progress.update(cascade.id) {
                    $0.code = mistaken
                    $0.passingCode = mistaken
                }
                progress.setExtra("url", .string(Self.launchMistake.address))
                lab.focusAtLaunch = true
            }
            lab.myPieces = true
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
        let lab = PieceAction(title: t("Open Pocket Browser", "Abrir o Navegador de bolso"), symbol: "globe") {
            self.route = .pocket
        }
        return BrowserPart.allCases.map { part in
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

    private func partEnd(_ part: BrowserPart) -> String {
        // In the middle of a sentence the title loses its capital, and the acronym stays: "CSS parser".
        let first = (book(part).checkpoints.first?.title ?? "").split(separator: " ")
            .map { $0 == $0.uppercased() ? String($0) : $0.lowercased() }.joined(separator: " ")
        return switch part {
        case .markup: t("End of the chapters on markup. Now write the pieces, starting with the \(first).",
                        "Fim dos capítulos sobre a marcação. Agora é escrever as peças, começando pelo \(first).")
        case .style: t("End of the chapters on style. Now write the pieces, starting with the \(first).",
                       "Fim dos capítulos sobre o estilo. Agora é escrever as peças, começando pelo \(first).")
        case .layout: t("End of the chapters on layout. Now write the pieces, starting with the \(first).",
                        "Fim dos capítulos sobre o layout. Agora é escrever as peças, começando pelas \(first).")
        case .pixels: t("End of the chapters on painting. Now write the pieces, starting with \(first).",
                        "Fim dos capítulos sobre a pintura. Agora é escrever as peças, começando pela \(first).")
        }
    }

    private func partFinished(_ part: BrowserPart) -> String {
        switch part {
        case .markup: t("Your engine reads HTML the way WebKit does, from characters to the tree. Open a page in the Pocket Browser and look at its tokens and its DOM.",
                        "O seu motor lê o HTML como o WebKit lê, dos caracteres à árvore. Abra uma página no Navegador de bolso e veja os tokens e o DOM dela.")
        case .style: t("Your engine gives every element the style WebKit gives it. In the Pocket Browser, click an element and look at the Style tab: the rules that matched, in the order the cascade sorted them.",
                       "O seu motor dá a cada elemento o estilo que o WebKit dá. No Navegador de bolso, clique num elemento e veja a aba Estilo: as regras que casaram, na ordem em que a cascata as pôs.")
        case .layout: t("Your engine puts every box and every word where WebKit puts them. In the Pocket Browser, the Boxes and Lines tabs show the tree and the lines of the page you are on, and a box or a line that lands somewhere else is outlined on both sides.",
                        "O seu motor põe cada caixa e cada palavra onde o WebKit põe. No Navegador de bolso, as abas Caixas e Linhas mostram a árvore e as linhas da página aberta, e uma caixa ou uma linha que cai em outro lugar aparece contornada nos dois lados.")
        case .pixels: engineFinished
        }
    }

    /// The end of the last part. Earlier parts may have pieces still to do, and the lab uses the
    /// reference in their place.
    private var engineFinished: String {
        // `allCheckpoints` comes from `parts`, which calls this function.
        let all = BrowserPart.allCases.flatMap { book($0).checkpoints }
        let own = Set(book(.pixels).checkpoints.map(\.id))
        let missing = all.count { !own.contains($0.id) && !progress.progress($0.id).solved }
        let done = t("Your engine draws the page, follows its links and goes back and forward on its own.",
                     "O seu motor desenha a página, segue os links e volta e avança sozinho.")
        let next = switch missing {
        // The code belongs to each language: pieces done in the other one do not count in My pieces here.
        case 0: LabPieces.solved(all: all.count, elsewhere: ownership(of: all).elsewhere, language) ?? t("Open the Pocket Browser and choose My pieces: every page of the site is drawn by your pieces from the first byte to the last pixel.",
                  "Abra o Navegador de bolso e escolha Minhas peças: cada página do site é desenhada pelas suas peças, do primeiro byte ao último pixel.")
        case 1: t("One of the \(all.count) pieces is still the reference. Write it, and every page in the Pocket Browser will be drawn by your code alone.",
                  "Uma das \(all.count) peças ainda é a de referência. Escreva essa peça, e cada página do Navegador de bolso será desenhada só pelo seu código.")
        default: t("\(missing) of the \(all.count) pieces are still the reference. Write them, and every page in the Pocket Browser will be drawn by your code alone.",
                   "\(missing) das \(all.count) peças ainda são as de referência. Escreva essas peças, e cada página do Navegador de bolso será desenhada só pelo seu código.")
        }
        return done + " " + next
    }

    func openCheckpoint(_ id: String) { route = .checkpoint(id) }
    func openReading(_ id: String) { route = .reading(id) }

    func extraAction(for checkpoint: Checkpoint) -> PieceAction? {
        PieceAction(
            title: t("Try in lab", "Ver no laboratório"),
            menuTitle: t("Try in Pocket Browser", "Ver no Navegador de bolso"),
            symbol: "globe",
            help: t("Run the Pocket Browser with your pieces", "Rodar o Navegador de bolso com as suas peças")
        ) {
            self.lab.myPieces = true
            self.route = .pocket
        }
    }

    func picture(for checkpoint: Checkpoint, run: TestResult, step: Int, scale: CGFloat) -> StepPicture? { nil }

    var referenceNote: String {
        t(
            "The other pieces in the tests are the reference: only yours are swapped in.",
            "As outras peças nos testes são a referência: só as suas entram no lugar."
        )
    }
}
