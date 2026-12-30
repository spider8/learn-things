import LearnCore
import SwiftUI

/// Um curso aberto dentro do app: o modelo dele e a janela que ele desenha. Cada módulo de
/// interface (TCPUI, SQLUI…) tem o seu, e o app só conversa com os cursos por aqui.
@MainActor
public protocol CourseHost: AnyObject {
    var course: CourseID { get }
    /// Uma parte da janela do app (`CourseWindow`), desenhada por este curso.
    func view(of part: CoursePart) -> AnyView
    func setLanguage(_ language: AppLanguage)
    /// Abre a confirmação de zerar o progresso deste curso.
    func requestReset()
    /// Links e atalhos do menu Ajuda enquanto o curso está aberto.
    func helpItems() -> [HelpItem]
    /// Grava agora o progresso que ainda espera o atraso do `ProgressFile`. O app chama antes de
    /// contar os resumos das Boas-vindas, que leem o arquivo, e antes de sair. Barato: sem nada
    /// esperando, não escreve nada.
    func saveProgress()
    /// O que fechar antes de o app sair, depois de `saveProgress`: no SQL, o PostgreSQL.
    func prepareToQuit() async
    /// Mostra um item do curso (um exercício, uma pergunta, um checkpoint) pelo id que ele tem
    /// no diário, com o curso já aberto ou não. Um id que o curso não conhece não muda nada.
    func reveal(item: String)
    /// Abre um exercício para refazer do zero na revisão do dia (`ReviewRun`), sem mexer no
    /// código salvo. Um id que o curso não sabe refazer não muda nada.
    func review(item: String, run: ReviewRun)
    /// Abre uma tela do curso como `-route` e `-anchor` a abririam na abertura: é para onde um
    /// resultado da busca leva (`SearchTarget`). Uma rota que o curso não conhece não muda nada.
    func open(route: String, anchor: String?)
    /// A rota da tela aberta agora, como em `-route`: onde ficam o marcador e a anotação. `nil`
    /// num curso que não abriu.
    var location: String? { get }
    /// Se as telas do curso seguem Visualizar ▸ Aumentar o texto (⌘+). Todos os cursos seguem;
    /// só a tela de um curso que não abriu não tem texto para aumentar.
    var scalesText: Bool { get }
    /// As leituras e os exercícios na ordem da barra lateral, e como abrir um deles.
    var path: [CourseStep] { get }
    func open(step key: String)
    /// Se ⌘[ e ⌘] voltam e avançam no histórico numa tela fora do caminho (a Visão geral, um laboratório).
    var stepsThroughHistory: Bool { get }
    /// O menu da tela aberta: o exercício, o checkpoint, o rascunho ou o capítulo. `nil` nas outras,
    /// onde o menu fica desligado e o ⌘↩ passa adiante, para o editor ou o botão da tela.
    /// O Anterior e o Próximo não entram aqui: o app os põe no fim dele, em qualquer tela.
    var screenMenu: MenuContent? { get }
    /// Os menus próprios do curso (o Navegar do Parsers, o Rede do TCP, o Navegar e o Banco do
    /// SQL). No máximo dois.
    func courseMenus(_ library: LibraryActions) -> [MenuContent]
}

public extension CourseHost {
    var scalesText: Bool { true }
    func courseMenus(_ library: LibraryActions) -> [MenuContent] { [] }
    func prepareToQuit() async {}
    var stepsThroughHistory: Bool { false }

    /// ⌘[ e ⌘]: a vizinha da tela aberta nesta hora. Sem vizinha, nada acontece.
    func step(_ direction: CourseSteps.Direction, _ library: LibraryActions) {
        if let steps = CourseSteps(path, at: location) {
            if let step = steps[direction] { open(step: step.key) }
        } else if stepsThroughHistory {
            (direction == .previous ? library.back : library.forward)?.go()
        }
    }
}

public struct HelpItem: Identifiable {
    public enum Action {
        case open(URL)
        case run(@MainActor () -> Void)
    }

    public let id = UUID()
    public let title: String
    public let action: Action
    /// Um separador antes deste item.
    public let startsGroup: Bool

    public init(_ title: String, url: String, startsGroup: Bool = false) {
        self.title = title
        action = .open(URL(string: url)!)
        self.startsGroup = startsGroup
    }

    public init(_ title: String, startsGroup: Bool = false, run: @escaping @MainActor () -> Void) {
        self.title = title
        action = .run(run)
        self.startsGroup = startsGroup
    }
}

/// Os itens de um curso que se respondem na tela de revisão (`StudyItem.Review.inline`), num
/// idioma, sem abrir o curso. A escolha é guardada pela revisão, e não pelo cartão: trocar de
/// idioma no meio desenha o mesmo cartão no outro idioma, com a resposta já dada.
@MainActor
public protocol ReviewDeck: AnyObject {
    /// As alternativas do item, na ordem em que o cartão as mostra: as teclas 1 a 4 as escolhem.
    func options(item: String) -> [String]
    func isRight(item: String, choice: String) -> Bool
    /// O enunciado e as alternativas; com `choice`, a resposta certa e a explicação.
    func card(item: String, choice: String?, choose: @escaping (String) -> Void) -> AnyView?
}

/// O progresso de um curso como as Boas-vindas do app mostram, lido do disco sem abrir o curso.
public struct CourseSummary: Sendable, Equatable {
    public var done: Int
    public var total: Int
    /// "exercícios", "checkpoints"…, já no idioma.
    public var unit: String
    /// O primeiro item ainda por resolver, já no idioma. Não é onde o curso reabre: abrir o
    /// curso volta à última tela aberta nele.
    public var next: String?
    /// Se o aluno já resolveu, tentou ou abriu algo além da Visão geral (`ProgressTally.started`).
    public var started: Bool
    /// Uma segunda conta, no curso que tem duas: no SQL, os exercícios dos capítulos ao lado dos
    /// da prática. O cartão a mostra embaixo da primeira; o curso só termina com as duas completas.
    public var secondary: Count?

    public struct Count: Sendable, Equatable {
        public var done: Int
        public var total: Int
        public var unit: String

        public init(done: Int, total: Int, unit: String) {
            self.done = done
            self.total = total
            self.unit = unit
        }
    }

    public init(done: Int, total: Int, unit: String, next: String? = nil) {
        self.done = done
        self.total = total
        self.unit = unit
        self.next = next
        started = done > 0
    }

    public init(_ tally: ProgressTally, unit: String, next: String?) {
        self.init(done: tally.done, total: tally.total, unit: unit, next: next)
        started = tally.started
    }

    public var fraction: Double { total == 0 ? 0 : Double(done) / Double(total) }
    public var finished: Bool {
        total > 0 && done == total && (secondary.map { $0.done == $0.total } ?? true)
    }
}

/// O que cada módulo de curso entrega ao app: como abrir o curso e como resumir o progresso.
///
/// `open` recebe o idioma, a tela que `-route` pediu para este curso (`chapter:ownership`, sem o
/// prefixo do curso), o resto da linha de comando, lido uma vez pelo app, e o diário de estudo
/// visto do curso. Um curso não lê o `UserDefaults` atrás de argumentos: o que ele precisa de lá
/// entra em `LaunchOptions`.
///
/// O resumo roda fora da thread principal, com os cursos ao mesmo tempo: lê só o que o
/// cartão mostra (os ids, o título do próximo e o arquivo de progresso), nunca o curso inteiro.
/// `seed`, `items`, `search` e `places` também rodam fora dela: o que o progresso dos dois idiomas
/// tem para o diário (`StudySeed.read`), os itens do curso no idioma, com o título e como voltam
/// na revisão, o que a busca global procura no curso, e as telas que ele abre por rota.
public struct CourseEntry: Sendable {
    public typealias Open = @MainActor (_ language: AppLanguage, _ route: String?, _ launch: LaunchOptions, _ study: CourseStudy) -> CourseHost

    public let id: CourseID
    public let open: Open
    public let summary: @Sendable (_ language: AppLanguage) -> CourseSummary
    public let seed: StudyLog.Seeder
    public let items: @Sendable (_ language: AppLanguage) -> [StudyItem]
    /// Os cartões da revisão, nos cursos que têm itens que se respondem nela.
    public let reviewDeck: @MainActor (_ language: AppLanguage) -> (any ReviewDeck)?
    public let search: @Sendable (_ language: AppLanguage) -> [SearchDocument]
    /// Todas as telas que o curso abre por rota, com o título no idioma.
    public let places: @Sendable (_ language: AppLanguage) -> [CoursePlace]

    public init(
        id: CourseID,
        open: @escaping Open,
        summary: @escaping @Sendable (AppLanguage) -> CourseSummary,
        seed: @escaping StudyLog.Seeder,
        items: @escaping @Sendable (AppLanguage) -> [StudyItem],
        reviewDeck: @escaping @MainActor (AppLanguage) -> (any ReviewDeck)? = { _ in nil },
        search: @escaping @Sendable (AppLanguage) -> [SearchDocument],
        places: @escaping @Sendable (AppLanguage) -> [CoursePlace]
    ) {
        self.id = id
        self.open = open
        self.summary = summary
        self.seed = seed
        self.items = items
        self.reviewDeck = reviewDeck
        self.search = search
        self.places = places
    }
}
