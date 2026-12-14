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
    /// O curso na janela; `nil` é uma das páginas do app (`page`).
    private(set) var current: CourseID?
    /// O que a janela mostra quando nenhum curso está aberto.
    private(set) var page: Page = .courses
    private(set) var summaries: [CourseID: CourseSummary] = [:]
    /// Os itens de cada curso no idioma, com os títulos que as páginas do diário mostram.
    private(set) var catalogs: [CourseID: [StudyItem]] = [:]
    /// O diário de estudo dos seis cursos.
    let study: StudyLog
    @ObservationIgnored private var hosts: [CourseID: CourseHost] = [:]
    @ObservationIgnored private var pendingRoute: String?
    @ObservationIgnored private let launch: LaunchOptions
    @ObservationIgnored private var refreshing: Task<Void, Never>?

    static let lastCourseKey = "lastCourse"

    enum Page: Hashable {
        /// As Boas-vindas, com todos os cursos.
        case courses
        case weakSpots
    }

    init(launch: LaunchOptions, defaults: UserDefaults = .standard) {
        self.launch = launch
        // Com `-test` o curso grava o progresso num arquivo temporário, e o diário também.
        let studyURL = launch.test == nil ? StudyLog.defaultURL : LearnResources.temporary("study-log-\(UUID().uuidString).json")
        study = StudyLog(url: studyURL, seeders: Dictionary(uniqueKeysWithValues: Courses.all.map { ($0.id, $0.seed) }))
        language = AppLanguage.resolve(launch: launch.language, defaults: defaults)
        AppLanguage.current = language
        for course in CourseID.allCases {
            LearnResources.importLegacyProgress(for: course)
        }
        // `-route rust/chapter:ownership` abre um curso numa tela; `-route library`, as Boas-vindas;
        // `-route weak`, os pontos fracos. Sem ele, o último curso aberto.
        if launch.route == "weak" {
            page = .weakSpots
        } else if let route = launch.route {
            let parts = route.split(separator: "/", maxSplits: 1).map(String.init)
            current = parts.first.flatMap(CourseID.init(rawValue:)).flatMap { Courses.ids.contains($0) ? $0 : nil }
            // A tela só vale para o curso da rota; `-route foo/bar` não a deixa para o próximo.
            pendingRoute = current != nil && parts.count > 1 ? parts[1] : nil
        } else {
            current = defaults.string(forKey: Self.lastCourseKey).flatMap(CourseID.init(rawValue:)).flatMap { Courses.ids.contains($0) ? $0 : nil }
        }
        // Depois da importação do progresso dos apps avulsos, que o diário lê.
        Task { [study] in await study.seedIfNeeded() }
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
        current = course
        if course == nil { page = .courses }
        UserDefaults.standard.set(course?.rawValue, forKey: Self.lastCourseKey)
    }

    func show(_ page: Page) {
        open(nil)
        self.page = page
    }

    /// Abre o curso no item, esteja o curso aberto ou não.
    func reveal(_ course: CourseID, item: String) {
        open(course)
        host(for: course).reveal(item: item)
    }

    /// Os pontos fracos dos cursos, do que o diário sabe e dos catálogos já lidos.
    var weakSpots: [WeakSpot] {
        WeakSpot.list(entries: study.entries, catalogs: Courses.ids.compactMap { id in catalogs[id].map { (id, $0) } })
    }

    func setLanguage(_ next: AppLanguage) {
        guard next != language else { return }
        language = next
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
        refreshing?.cancel()
        let language = language
        refreshing = Task {
            async let next = Self.summaries(in: language)
            async let items = Self.catalogs(in: language)
            let (counted, listed) = await (next, items)
            guard !Task.isCancelled, language == self.language else { return }
            summaries = counted
            catalogs = listed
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
    nonisolated private static func summaries(in language: AppLanguage) async -> [CourseID: CourseSummary] {
        await withTaskGroup { group in
            for entry in Courses.all {
                group.addTask { (entry.id, entry.summary(language)) }
            }
            return await group.reduce(into: [:]) { $0[$1.0] = $1.1 }
        }
    }

    var actions: LibraryActions {
        LibraryActions(open: { [weak self] in self?.open($0) })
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
    }
}
