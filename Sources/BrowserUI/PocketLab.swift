import BrowserCore
import Foundation
import LearnCore
import Observation
import PieceCore
import PieceUI

/// O que a página manda depois de cada navegação, clique ou comparação: o estado que a barra de
/// endereço e o painel mostram.
struct PageState: Decodable, Equatable {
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
    /// A exceção de uma peça, ou um endereço que não abriu.
    let crash: String?
    let tokens: [String]
    let dom: [String]
    let boxes: [String]
    let lines: [BlockLines]
    /// nil enquanto o lado do WebKit não terminou de carregar.
    let diffs: [String]?
    let selected: Selected?
}

/// O laboratório Navegador de bolso: a página roda o motor do curso e o WebKit lado a lado; aqui
/// fica o que ela precisa (o HTML, o site, o primeiro endereço) e o que ela conta.
@MainActor
@Observable
final class PocketLab {
    /// As abas do painel.
    enum Tab: String, CaseIterable, Hashable {
        case tokens, dom, style, boxes, lines
    }

    let engine: BrowserEngine
    private let progress: PieceProgressStore
    private let resources: URL
    private(set) var language: AppLanguage
    weak var course: CourseModel?

    private(set) var page: BrowserPage?
    /// Muda a cada página nova, para a vista recarregar mesmo com o mesmo HTML.
    private(set) var generation = 0
    private(set) var failure: String?
    private(set) var state: PageState?
    private var building = false

    /// O que está escrito na barra de endereço; segue a página até o aluno digitar.
    var address = ""
    var tab: Tab = .dom
    /// O elemento a selecionar quando a página contar que está de pé (`-view style`).
    @ObservationIgnored var selectAtLaunch: String?

    /// Os comandos que a vista manda à página.
    @ObservationIgnored var send: ((String) -> Void)?

    init(engine: BrowserEngine, progress: PieceProgressStore, resources: URL, language: AppLanguage) {
        self.engine = engine
        self.progress = progress
        self.resources = resources
        self.language = language
    }

    func t(_ en: String, _ pt: String) -> String { language.t(en, pt) }

    var refused: CompileError? { page?.refused }

    /// Com as peças do aluno que passaram em tudo no lugar das de referência. Trocar monta a
    /// página de novo, no mesmo endereço.
    var myPieces: Bool {
        get { progress.extra("myPieces")?.bool ?? false }
        set {
            guard newValue != myPieces else { return }
            progress.setExtra("myPieces", .bool(newValue))
            Task { await rebuild() }
        }
    }

    var minePieces: [MinePiece] { myPieces ? (course?.minePieces ?? []) : [] }

    /// O último endereço aberto, para o laboratório voltar a ele.
    private var savedURL: String? { progress.extra("url")?.string }

    // MARK: A página

    func loadIfNeeded() async {
        guard page == nil, !building else { return }
        await rebuild()
    }

    func reload(language next: AppLanguage) {
        language = next
        Task { await rebuild() }
    }

    private func rebuild() async {
        building = true
        defer { building = false }
        let site: [String: String]
        do {
            site = try BrowserSources.site(from: resources, language: language)
        } catch {
            failure = t("The pocket site did not load: \(error.localizedDescription)", "O site de bolso não carregou: \(error.localizedDescription)")
            return
        }
        let title = t("Pocket Browser", "Navegador de bolso")
        switch await engine.page(mine: minePieces, site: site, address: savedURL, title: title, language: language) {
        case .success(let built):
            failure = nil
            page = built
            generation += 1
        case .failure(let error):
            failure = t("The browser failed to load: \(error)", "O navegador não carregou: \(error)")
        }
    }

    // MARK: O que a página conta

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
        if let selector = selectAtLaunch {
            selectAtLaunch = nil
            send?("__page.selectFirst(\(PieceRunner.jsString(selector)))")
        }
    }

    // MARK: Ações

    func go() {
        let typed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !typed.isEmpty else { return }
        send?("__page.go(\(PieceRunner.jsString(typed)))")
    }

    func back() { send?("__page.back()") }
    func forward() { send?("__page.forward()") }
    func reloadPage() { send?("__page.reload()") }
    func home() { send?("__page.home()") }
}
