import LearnCore
import LearnUI
import Observation
import SwiftUI

/// O app inteiro: o idioma, o curso aberto e os cursos já abertos nesta execução. Um curso só
/// é carregado quando o aluno entra nele, e fica carregado até o app sair: voltar a ele não
/// perde a tela, o código no editor nem o resultado dos testes.
@MainActor
@Observable
final class Library {
    private(set) var language: AppLanguage {
        didSet { AppLanguage.current = language }
    }
    /// O idioma da abertura, que os menus do sistema mantêm até o app reabrir.
    let menuLanguage: AppLanguage
    /// O curso na janela; `nil` é uma das páginas do app (`page`).
    private(set) var current: CourseID?
    /// O que a janela mostra quando nenhum curso está aberto.
    private(set) var page: Page = .courses {
        didSet { UserDefaults.standard.set(page.rawValue, forKey: Self.lastPageKey) }
    }
    private(set) var summaries: [CourseID: CourseSummary] = [:]
    /// Os itens de cada curso no idioma, com os títulos que as páginas do diário mostram.
    private(set) var catalogs: [CourseID: [StudyItem]] = [:]
    /// As telas de cada curso no idioma, na ordem do curso, como a exportação as lista.
    private(set) var placeLists: [CourseID: [CoursePlace]] = [:] {
        didSet {
            places = placeLists.mapValues { list in Dictionary(list.map { ($0.route, $0) }, uniquingKeysWith: { first, _ in first }) }
        }
    }
    /// As mesmas telas pela rota: os títulos dos capítulos lidos no histórico e das anotações.
    private(set) var places: [CourseID: [String: CoursePlace]] = [:]
    /// O diário de estudo dos cursos.
    let study: StudyLog
    /// O que foi estudado em cada dia, para a sequência e a página Histórico.
    let history: StudyHistory
    /// Os marcadores e as anotações das telas dos cursos.
    let notes: PageNotes
    /// O popover da anotação da tela aberta, que o botão da barra e o menu Curso abrem.
    var editingNote = false
    /// Ajuda ▸ Comandos do modo vim.
    var showsVimHelp = false
    /// A revisão do dia em andamento: a fila fica fixa enquanto o aluno responde.
    private(set) var review: ReviewSession?
    /// Por onde o aluno passou, para o Voltar e o Avançar da barra; começa na primeira tela aberta.
    private var visits: VisitHistory<Place>?
    /// A busca global (⌘K).
    let search = GlobalSearch()
    /// O Explicar dos erros dos exercícios, com o modelo do Mac.
    let explainer: ErrorExplainer
    /// As palavras da busca que abriu uma tela, grifadas nela até o aluno sair dela.
    private(set) var highlight: SearchHighlight?
    @ObservationIgnored private var hosts: [CourseID: CourseHost] = [:]
    @ObservationIgnored private var decks: [CourseID: any ReviewDeck] = [:]
    @ObservationIgnored private var pendingRoute: String?
    @ObservationIgnored private let launch: LaunchOptions
    @ObservationIgnored private var refreshing: Task<Void, Never>?

    static let lastCourseKey = "lastCourse"
    static let lastPageKey = "lastPage"

    struct SearchHighlight: Equatable {
        let course: CourseID
        let route: String
        let terms: [String]
    }

    /// Uma tela da janela: uma página do app ou uma tela de curso.
    enum Place: Hashable {
        case page(Page)
        case screen(CourseID, route: String)
    }

    enum Page: String, Hashable {
        /// As Boas-vindas, com todos os cursos.
        case courses
        case review
        case weakSpots
        case history
        case notes
    }

    init(launch: LaunchOptions, defaults: UserDefaults = .standard) {
        self.launch = launch
        explainer = ErrorExplainer.forLaunch(launch.explain)
        // Com `-test` o curso grava o progresso num arquivo temporário, e o diário também.
        let studyURL = launch.test == nil ? StudyLog.defaultURL : LearnResources.temporary("study-log-\(UUID().uuidString).json")
        let historyURL = launch.test == nil ? StudyHistory.defaultURL : LearnResources.temporary("history-\(UUID().uuidString).json")
        history = StudyHistory(url: historyURL)
        notes = PageNotes(url: launch.test == nil ? PageNotes.defaultURL : LearnResources.temporary("notes-\(UUID().uuidString).json"))
        study = StudyLog(url: studyURL, seeders: Dictionary(uniqueKeysWithValues: Courses.all.map { ($0.id, $0.seed) }), history: history)
        let start = AppLanguage.resolve(launch: launch.language, defaults: defaults)
        language = start
        menuLanguage = start
        AppLanguage.current = language
        for course in CourseID.allCases {
            LearnResources.importLegacyProgress(for: course)
        }
        // `-route rust/chapter:ownership` abre um curso numa tela; `-route library`, as Boas-vindas;
        // `-route review`, a revisão do dia; `-route weak`, os pontos fracos; `-route history`, o
        // histórico; `-route notes`, os marcadores e as anotações. Sem ele, o último curso aberto
        // ou, se o app fechou numa página dele, essa página.
        if launch.route == "weak" {
            page = .weakSpots
        } else if launch.route == "history" {
            page = .history
        } else if launch.route == "notes" {
            page = .notes
        } else if launch.route == "review" {
            page = .review
        } else if let route = launch.route {
            let parts = route.split(separator: "/", maxSplits: 1).map(String.init)
            current = parts.first.flatMap(CourseID.init(rawValue:)).flatMap { Courses.ids.contains($0) ? $0 : nil }
            // A tela só vale para o curso da rota; `-route foo/bar` não a deixa para o próximo.
            pendingRoute = current != nil && parts.count > 1 ? parts[1] : nil
        } else {
            current = defaults.string(forKey: Self.lastCourseKey).flatMap(CourseID.init(rawValue:)).flatMap { Courses.ids.contains($0) ? $0 : nil }
            if current == nil { page = defaults.string(forKey: Self.lastPageKey).flatMap(Page.init(rawValue:)) ?? .courses }
        }
        search.setLanguage(language)
        if let query = launch.search {
            search.present()
            search.query = query
        }
        // Depois da importação do progresso dos apps avulsos, que o diário lê.
        Task { [study] in await study.seedIfNeeded() }
        // Os títulos das telas (anotações, histórico) servem também a quem abre direto num curso.
        refreshSummaries()
        search.notes = { [weak self] in self?.noteDocuments() ?? [] }
    }

    var host: CourseHost? { current.map(host(for:)) }

    func host(for course: CourseID) -> CourseHost {
        if let open = hosts[course] { return open }
        let route = pendingRoute
        pendingRoute = nil
        let host = Courses.entry(course).open(language, route, launch, CourseStudy(course: course, recorder: study))
        hosts[course] = host
        return host
    }

    func open(_ course: CourseID?) {
        search.dismiss()
        editingNote = false
        highlight = nil
        current = course
        if course == nil { page = .courses }
        UserDefaults.standard.set(course?.rawValue, forKey: Self.lastCourseKey)
    }

    func show(_ page: Page) {
        open(nil)
        self.page = page
        if page == .review { startReview() }
    }

    /// A tela na janela agora.
    var place: Place {
        openPage.map { .screen($0.course, route: $0.route) } ?? .page(page)
    }

    /// A tela mudou, por qualquer caminho: a barra lateral, um link do curso, o menu ou a busca.
    func placeChanged() {
        guard visits != nil else {
            visits = VisitHistory(start: place)
            return
        }
        visits?.visit(place)
        search.dismiss()
        // O grifo de outra tela não volta quando o aluno voltar a ela.
        if highlightTerms.isEmpty { highlight = nil }
    }

    /// ⌘[ e ⌘]. Com a folha do vim aberta, a tela mudaria atrás dela.
    func step(_ direction: CourseSteps.Direction) {
        guard !showsVimHelp else { return }
        host?.step(direction, actions)
    }

    func goBack() { visits?.goBack().map(reopen) }
    func goForward() { visits?.goForward().map(reopen) }

    private func reopen(_ place: Place) {
        switch place {
        case .screen(let course, let route):
            open(course, route: route)
        case .page(let page):
            open(nil)
            self.page = page
            // A revisão de hoje volta como estava, até no resumo do fim.
            if page == .review, review?.day != study.today { startReview() }
        }
    }

    private func title(_ place: Place) -> String {
        switch place {
        case .page(let page): page.title(language)
        case .screen(let course, let route):
            [course.title(language), self.place(course, route)?.title].compactMap { $0 }.joined(separator: " · ")
        }
    }

    /// Abre o curso no item, esteja o curso aberto ou não.
    func reveal(_ course: CourseID, item: String) {
        open(course)
        host(for: course).reveal(item: item)
    }

    /// A tela de curso aberta agora, onde o marcador e a anotação ficam.
    var openPage: (course: CourseID, route: String)? {
        guard let host, let route = host.location else { return nil }
        return (host.course, route)
    }

    /// O título de uma tela no idioma, do catálogo de lugares.
    func place(_ course: CourseID, _ route: String) -> CoursePlace? {
        places[course]?[route]
    }

    /// As anotações com texto, para a busca: o título e o lugar são os da tela.
    private func noteDocuments() -> [(CourseID, [SearchDocument])] {
        let written = notes.all.filter(\.note.hasText)
        return Courses.ids.map { course in
            (course, written.filter { $0.course == course }.map { page in
                let place = place(course, page.route)
                return SearchDocument(kind: .note, title: place?.title ?? page.route, place: place?.place,
                                      text: page.note.text, target: SearchTarget(route: page.route))
            })
        }
    }

    /// Abre uma tela do curso pela rota, como `-route` a abriria, rolada até a seção `anchor`.
    func open(_ course: CourseID, route: String, section: String? = nil) {
        open(course)
        let jump = section.map { id in self.section(course, route, id)?.jump ?? id }
        host(for: course).open(route: route, anchor: jump)
    }

    /// Uma seção marcada, pelo catálogo de lugares; `nil` se a tela não a tem mais.
    func section(_ course: CourseID, _ route: String, _ id: String) -> CourseSection? {
        place(course, route)?.sections.first { $0.id == id }
    }

    /// As seções marcadas da tela aberta, e como marcar outra, para o título de cada seção.
    var sectionMarks: SectionMarks? {
        guard let page = openPage else { return nil }
        let notes = notes
        return SectionMarks(marked: Set(notes.note(page.course, page.route)?.sections ?? [])) {
            notes.toggleSection($0, page.course, page.route)
        }
    }

    /// Abre o curso no lugar de um resultado da busca e fecha o painel.
    func open(_ hit: SearchHit) {
        open(hit.course)
        let target = hit.document.target
        host(for: hit.course).open(route: target.route, anchor: target.anchor)
        // O que uma anotação achou está nela, e não na página.
        if hit.document.kind != .note {
            highlight = SearchHighlight(course: hit.course, route: target.route, terms: hit.terms)
        }
    }

    /// As palavras a grifar na tela aberta: as da busca, se ela é a tela do resultado.
    var highlightTerms: [String] {
        guard let highlight, let page = openPage, page.course == highlight.course, page.route == highlight.route else { return [] }
        return highlight.terms
    }

    /// Os pontos fracos dos cursos, do que o diário sabe e dos catálogos já lidos.
    var weakSpots: [WeakSpot] {
        WeakSpot.list(entries: study.entries, catalogs: Courses.ids.compactMap { id in catalogs[id].map { (id, $0) } })
    }

    /// O que falta revisar hoje, contado ao vivo do diário.
    var reviewQueue: [ReviewRef] {
        StudySchedule.queue(entries: study.entries, catalogs: loadedCatalogs, today: study.today, allowed: [.inline, .redo])
    }

    var nextReview: (day: StudyDay, count: Int)? {
        StudySchedule.nextDue(entries: study.entries, catalogs: loadedCatalogs, after: study.today, allowed: [.inline, .redo])
    }

    private var loadedCatalogs: [(CourseID, [StudyItem])] {
        Courses.ids.compactMap { id in catalogs[id].map { (id, $0) } }
    }

    func item(_ ref: ReviewRef) -> StudyItem? {
        catalogs[ref.course]?.first { $0.id == ref.id }
    }

    func deck(_ course: CourseID) -> (any ReviewDeck)? {
        if let deck = decks[course] { return deck }
        let deck = Courses.entry(course).reviewDeck(language)
        decks[course] = deck
        return deck
    }

    /// Começa a revisão do dia, a não ser que uma de hoje ainda esteja pela metade. Itens que o
    /// curso não sabe mais mostrar (um conteúdo que mudou) ficam de fora.
    func startReview() {
        if let review, !review.finished, review.day == study.today { return }
        restartReview()
    }

    /// Uma revisão nova com o que ainda falta hoje, como os itens pulados. O resumo do fim conta
    /// também o que já foi respondido hoje.
    func restartReview() {
        let refs = reviewQueue.filter {
            item($0)?.review == .redo || deck($0.course)?.options(item: $0.id).isEmpty == false
        }
        review = ReviewSession(day: study.today, items: refs, continuing: review)
    }

    func answerReview(_ choice: String) {
        guard let review, let ref = review.current, review.choice == nil, let deck = deck(ref.course) else { return }
        let outcome: ReviewOutcome = deck.isRight(item: ref.id, choice: choice) ? .right : .wrong
        review.answer(choice, outcome)
        study.review(ref, outcome)
    }

    /// Abre o exercício no curso, para refazer do zero. O curso devolve o resultado e o aluno à
    /// revisão.
    func redo(_ ref: ReviewRef) {
        let run = ReviewRun(item: ref.id, finish: { [weak self] outcome in
            self?.finishRedo(ref, outcome)
        }, back: { [weak self] in
            self?.show(.review)
        })
        open(ref.course)
        host(for: ref.course).review(item: ref.id, run: run)
    }

    private func finishRedo(_ ref: ReviewRef, _ outcome: ReviewOutcome) {
        study.review(ref, outcome)
        if let review, review.current == ref, review.choice == nil { review.answer(Self.redone, outcome) }
    }

    /// A "escolha" de um exercício refeito, que não tem alternativas.
    static let redone = "redone"

    func setLanguage(_ next: AppLanguage) {
        guard next != language else { return }
        language = next
        decks = [:]
        // A explicação aberta foi escrita no outro idioma.
        explainer.close()
        search.setLanguage(next)
        next.save()
        hosts.values.forEach { $0.setLanguage(next) }
        refreshSummaries()
    }

    /// Conta o progresso dos cursos fora da thread principal. Até a contagem chegar, as
    /// Boas-vindas mostram a anterior; uma contagem feita no idioma de antes é descartada.
    /// A contagem lê os arquivos, então os cursos abertos gravam antes o que ainda espera o
    /// atraso: um exercício resolvido logo antes de voltar às Boas-vindas já entra no cartão.
    func refreshSummaries() {
        hosts.values.forEach { $0.saveProgress() }
        study.flush()
        notes.flush()
        refreshing?.cancel()
        let language = language
        refreshing = Task {
            async let next = Self.summaries(in: language)
            async let items = Self.catalogs(in: language)
            async let screens = Self.places(in: language)
            let (counted, listed, opened) = await (next, items, screens)
            guard !Task.isCancelled, language == self.language else { return }
            summaries = counted
            catalogs = listed
            placeLists = opened
            // Com `-route review` a página abre antes dos catálogos, que dizem o que revisar.
            if page == .review, current == nil, review?.items.isEmpty != false { restartReview() }
        }
    }

    @concurrent
    nonisolated private static func catalogs(in language: AppLanguage) async -> [CourseID: [StudyItem]] {
        await withTaskGroup { group in
            for entry in Courses.all {
                group.addTask { (entry.id, entry.items(language)) }
            }
            return await group.reduce(into: [:]) { $0[$1.0] = $1.1 }
        }
    }

    @concurrent
    nonisolated private static func places(in language: AppLanguage) async -> [CourseID: [CoursePlace]] {
        await withTaskGroup { group in
            for entry in Courses.all {
                group.addTask { (entry.id, entry.places(language)) }
            }
            return await group.reduce(into: [:]) { $0[$1.0] = $1.1 }
        }
    }

    @concurrent
    nonisolated private static func summaries(in language: AppLanguage) async -> [CourseID: CourseSummary] {
        await withTaskGroup { group in
            for entry in Courses.all {
                group.addTask { (entry.id, entry.summary(language)) }
            }
            return await group.reduce(into: [:]) { $0[$1.0] = $1.1 }
        }
    }

    var actions: LibraryActions {
        LibraryActions(
            open: { [weak self] in self?.open($0) },
            back: visits?.previous.map { place in .init(title: title(place)) { [weak self] in self?.goBack() } },
            forward: visits?.next.map { place in .init(title: title(place)) { [weak self] in self?.goForward() } }
        )
    }

    func t(_ en: String, _ pt: String) -> String { language.t(en, pt) }

    /// Antes de sair, cada curso aberto grava o progresso e fecha o que precisa (o PostgreSQL
    /// do SQL).
    func prepareToQuit() async {
        for host in hosts.values {
            host.saveProgress()
            await host.prepareToQuit()
        }
        study.flush()
        notes.flush()
    }
}
