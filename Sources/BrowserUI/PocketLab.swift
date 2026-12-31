import BrowserCore
import Foundation
import LearnCore
import Observation
import PieceCore
import PieceUI

/// What the page sends after each navigation, click, or comparison: the state that the address bar
/// and the panel show.
struct PageState: Decodable, Equatable {
    /// A DOM node: the tag name, the text in quotes, or the comment.
    struct DOMRow: Decodable, Equatable {
        struct Attribute: Decodable, Equatable {
            let name: String
            let value: String
        }

        let depth: Int
        let kind: String
        let text: String
        let attrs: [Attribute]
        /// The element that a click on the row picks: the path of indices from html ("1.0.2").
        let path: String?
    }

    /// A layout box. Only block and anonymous ones have a place of their own; the others live in the lines.
    struct BoxRow: Decodable, Equatable {
        struct Frame: Decodable, Equatable {
            let x, y, width, height: String
        }

        let depth: Int
        let kind: String
        let label: String
        let frame: Frame?
        let path: String?
    }

    struct BlockLines: Decodable, Equatable {
        let block: String
        let lines: [String]
    }

    struct Rule: Decodable, Equatable {
        let origin: String
        let selector: String
        let specificity: String
        let declarations: [String]
    }

    /// A difference from WebKit: the judge's text, what differs, and the value on each side.
    struct Difference: Decodable, Equatable {
        let text: String
        let subject: String
        let mineValue: String
        let webkitValue: String

        /// The openings the judge writes in English, and what the screen shows in each language.
        private static let kinds: [(prefix: String, en: String, pt: String)] = [
            ("style ", "style of ", "estilo de "),
            ("box ", "box of ", "caixa de "),
            ("inline ", "inline box of ", "caixa em linha de "),
            ("text nodes", "number of text nodes", "número de textos"),
            ("text ", "text ", "texto "),
            ("word count", "number of words", "número de palavras"),
            ("word ", "word ", "palavra "),
            ("break before word ", "break before word ", "quebra antes da palavra "),
            ("hit at ", "click at ", "clique em "),
            ("tree differs at line ", "the tree differs at line ", "a árvore difere na linha "),
            ("no element at ", "no element at ", "nenhum elemento em "),
        ]

        func title(_ language: AppLanguage) -> String {
            guard let kind = Self.kinds.first(where: { subject.hasPrefix($0.prefix) }) else { return subject }
            return language.t(kind.en, kind.pt) + subject.dropFirst(kind.prefix.count)
        }

        /// One side's value. For a break, the judge says whether it exists; for a click, `null` is
        /// no element.
        func shown(_ value: String, _ language: AppLanguage) -> String {
            switch value {
            case "true": language.t("yes", "sim")
            case "false": language.t("no", "não")
            case "null": language.t("nothing", "nada")
            default: value
            }
        }
    }

    struct Selected: Decodable, Equatable {
        let label: String
        let rules: [Rule]
        let declared: [String]
        let computed: [[String]]
    }

    let url: String
    let title: String
    let canBack: Bool
    let canForward: Bool
    /// A piece's exception, or an address that didn't open.
    let crash: String?
    let tokens: [String]
    let dom: [DOMRow]
    let boxes: [BoxRow]
    let lines: [BlockLines]
    /// nil while the WebKit side hasn't finished loading.
    let diffs: [Difference]?
    /// The difference chosen on the page or in the panel, by its index in `diffs`.
    let focus: Int?
    /// Whether the page is drawing the differences over both sides.
    let overlay: Bool
    let selected: Selected?
    /// The engine stopped before building the page: with no tree, the tabs have nothing to show.
    var isUnbuilt: Bool { crash != nil && dom.isEmpty }
    /// The chosen element's row in `dom` and in `boxes`.
    let domRow: Int?
    let boxRow: Int?
}

/// The pocket browser lab: the page runs the course's engine and WebKit side by side; here are what
/// it needs (the HTML, the site, the first address) and what it reports.
@MainActor
@Observable
final class PocketLab {
    /// The panel's tabs.
    enum Tab: String, CaseIterable, Hashable {
        case tokens, dom, style, boxes, lines
    }

    let engine: BrowserEngine
    private let progress: PieceProgressStore
    private let resources: URL
    private(set) var language: AppLanguage
    weak var course: CourseModel?

    private(set) var page: BrowserPage?
    /// Changes with each new page, so that the view reloads even with the same HTML.
    private(set) var generation = 0
    private(set) var failure: String?
    private(set) var state: PageState?
    private var building = false
    /// The learner's pieces the page was built with. Solving a piece again doesn't rebuild the page
    /// right away: the next time the lab appears, it compares and rebuilds.
    @ObservationIgnored private var builtWith: [MinePiece] = []

    /// What is written in the address bar; it follows the page until the learner types.
    var address = ""
    var tab: Tab = .dom
    /// The element to select when the page reports that it is up (`-view style`).
    @ObservationIgnored var selectAtLaunch: String?
    /// Choose the first difference as soon as the comparison finishes (`-test mistake`).
    @ObservationIgnored var focusAtLaunch = false

    /// The commands the view sends to the page.
    @ObservationIgnored var send: ((String) -> Void)?

    init(engine: BrowserEngine, progress: PieceProgressStore, resources: URL, language: AppLanguage) {
        self.engine = engine
        self.progress = progress
        self.resources = resources
        self.language = language
    }

    func t(_ en: String, _ pt: String) -> String { language.t(en, pt) }

    var refused: CompileError? { page?.refused }

    /// With the learner's pieces that passed everything in place of the reference ones. Switching
    /// builds the page again, at the same address.
    var myPieces: Bool {
        get { progress.extra("myPieces")?.bool ?? false }
        set {
            guard newValue != myPieces else { return }
            progress.setExtra("myPieces", .bool(newValue))
            Task { await rebuild() }
        }
    }

    var minePieces: [MinePiece] { myPieces ? (course?.minePieces ?? []) : [] }

    /// The differences from WebKit drawn over the page. The lab remembers the choice.
    var showsDifferences: Bool {
        get { progress.extra("overlay")?.bool ?? true }
        set {
            progress.setExtra("overlay", .bool(newValue))
            send?("__page.setOverlay(\(newValue))")
        }
    }

    /// The last address opened, for the lab to go back to it.
    private var savedURL: String? { progress.extra("url")?.string }

    // MARK: The page

    func loadIfNeeded() async {
        guard page == nil else { return await refreshPieces() }
        guard !building else { return }
        await rebuild()
    }

    /// Rebuilds the page if the learner's pieces changed since the last build.
    func refreshPieces() async {
        guard page != nil, !building, minePieces != builtWith else { return }
        await rebuild()
    }

    func reload(language next: AppLanguage) {
        language = next
        Task { await rebuild() }
    }

    private func rebuild() async {
        building = true
        defer { building = false }
        let mine = minePieces
        builtWith = mine
        let site: [String: String]
        do {
            site = try BrowserSources.site(from: resources, language: language)
        } catch {
            failure = t("The pocket site did not load: \(error.localizedDescription)", "O site de bolso não carregou: \(error.localizedDescription)")
            return
        }
        let title = t("Pocket Browser", "Navegador de bolso")
        switch await engine.page(mine: mine, site: site, address: savedURL, title: title, language: language) {
        case .success(let built):
            failure = nil
            page = built
            generation += 1
        case .failure(let error):
            failure = t("The browser failed to load: \(error)", "O navegador não carregou: \(error)")
        }
    }

    // MARK: What the page reports

    func received(_ message: [String: Any]) {
        guard JSONSerialization.isValidJSONObject(message),
              let data = try? JSONSerialization.data(withJSONObject: message),
              let next = try? JSONDecoder().decode(PageState.self, from: data) else { return }
        if next.url != state?.url {
            address = next.url
            if !next.url.isEmpty {
                progress.setExtra("url", .string(next.url))
            }
        }
        state = next
        // Each new page starts with the overlay on; the learner's choice applies to all of them.
        if next.overlay != showsDifferences {
            send?("__page.setOverlay(\(showsDifferences))")
        }
        if let selector = selectAtLaunch {
            selectAtLaunch = nil
            send?("__page.selectFirst(\(PieceRunner.jsString(selector)))")
        }
        if focusAtLaunch, let diffs = next.diffs {
            focusAtLaunch = false
            if !diffs.isEmpty { focus(0) }
        }
    }

    // MARK: Actions

    func go() {
        let typed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !typed.isEmpty else { return }
        send?("__page.open(\(PieceRunner.jsString(typed)))")
    }

    func back() { send?("__page.back()") }
    func forward() { send?("__page.forward()") }
    func reloadPage() { send?("__page.reload()") }
    func home() { send?("__page.home()") }
    /// Chooses a difference: the page selects its element and brings it into view.
    func focus(_ index: Int) { send?("__page.focus(\(index))") }
    /// Chooses the element of a tree row and brings it into view.
    func choose(_ path: String) { send?("__page.choose(\(PieceRunner.jsString(path)))") }
}
