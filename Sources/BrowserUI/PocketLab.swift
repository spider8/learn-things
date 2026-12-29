import BrowserCore
import Foundation
import LearnCore
import Observation
import PieceCore
import PieceUI

/// O que a página manda depois de cada navegação, clique ou comparação: o estado que a barra de
/// endereço e o painel mostram.
struct PageState: Decodable, Equatable {
    /// Um nó do DOM: o nome da tag, o texto entre aspas ou o comentário.
    struct DOMRow: Decodable, Equatable {
        struct Attribute: Decodable, Equatable {
            let name: String
            let value: String
        }

        let depth: Int
        let kind: String
        let text: String
        let attrs: [Attribute]
        /// O elemento que um clique na linha escolhe: o caminho de índices desde o html ("1.0.2").
        let path: String?
    }

    /// Uma caixa do layout. Só as de bloco e as anônimas têm lugar próprio; as outras moram nas linhas.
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

    /// Uma diferença do WebKit: o texto do juiz, o que difere e o valor de cada lado.
    struct Difference: Decodable, Equatable {
        let text: String
        let subject: String
        let mineValue: String
        let webkitValue: String

        /// Os começos que o juiz escreve em inglês, e o que a tela mostra em cada idioma.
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

        /// O valor de um lado. Numa quebra o juiz diz se ela existe; num clique, `null` é nenhum elemento.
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
    /// A exceção de uma peça, ou um endereço que não abriu.
    let crash: String?
    let tokens: [String]
    let dom: [DOMRow]
    let boxes: [BoxRow]
    let lines: [BlockLines]
    /// nil enquanto o lado do WebKit não terminou de carregar.
    let diffs: [Difference]?
    /// A diferença escolhida na página ou no painel, pelo índice em `diffs`.
    let focus: Int?
    /// Se a página está desenhando as diferenças sobre os dois lados.
    let overlay: Bool
    let selected: Selected?
    /// O motor parou antes de montar a página: sem árvore, as abas não têm o que mostrar.
    var isUnbuilt: Bool { crash != nil && dom.isEmpty }
    /// A linha do elemento escolhido em `dom` e em `boxes`.
    let domRow: Int?
    let boxRow: Int?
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
    /// As peças do aluno com que a página foi montada. Resolver uma peça de novo não remonta a
    /// página na hora: a próxima vez que o laboratório aparece, ele compara e remonta.
    @ObservationIgnored private var builtWith: [MinePiece] = []

    /// O que está escrito na barra de endereço; segue a página até o aluno digitar.
    var address = ""
    var tab: Tab = .dom
    /// O elemento a selecionar quando a página contar que está de pé (`-view style`).
    @ObservationIgnored var selectAtLaunch: String?
    /// Escolher a primeira diferença assim que a comparação terminar (`-test mistake`).
    @ObservationIgnored var focusAtLaunch = false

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

    /// As diferenças do WebKit desenhadas sobre a página. O laboratório lembra a escolha.
    var showsDifferences: Bool {
        get { progress.extra("overlay")?.bool ?? true }
        set {
            progress.setExtra("overlay", .bool(newValue))
            send?("__page.setOverlay(\(newValue))")
        }
    }

    /// O último endereço aberto, para o laboratório voltar a ele.
    private var savedURL: String? { progress.extra("url")?.string }

    // MARK: A página

    func loadIfNeeded() async {
        guard page == nil else { return await refreshPieces() }
        guard !building else { return }
        await rebuild()
    }

    /// Remonta a página se as peças do aluno mudaram desde a última montagem.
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
        // Cada página nova começa com a sobreposição ligada; a escolha do aluno vale para todas.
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

    // MARK: Ações

    func go() {
        let typed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !typed.isEmpty else { return }
        send?("__page.open(\(PieceRunner.jsString(typed)))")
    }

    func back() { send?("__page.back()") }
    func forward() { send?("__page.forward()") }
    func reloadPage() { send?("__page.reload()") }
    func home() { send?("__page.home()") }
    /// Escolhe uma diferença: a página seleciona o elemento dela e a traz para a vista.
    func focus(_ index: Int) { send?("__page.focus(\(index))") }
    /// Escolhe o elemento de uma linha das árvores e o traz para a vista.
    func choose(_ path: String) { send?("__page.choose(\(PieceRunner.jsString(path)))") }
}
