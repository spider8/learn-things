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
    /// O curso na janela; `nil` são as Boas-vindas com todos os cursos.
    private(set) var current: CourseID?
    private(set) var summaries: [CourseID: CourseSummary] = [:]
    @ObservationIgnored private var hosts: [CourseID: CourseHost] = [:]
    @ObservationIgnored private var pendingRoute: String?
    @ObservationIgnored private let launch: LaunchOptions

    static let lastCourseKey = "lastCourse"

    init(launch: LaunchOptions, defaults: UserDefaults = .standard) {
        self.launch = launch
        language = AppLanguage.resolve(launch: launch.language, defaults: defaults)
        AppLanguage.current = language
        for course in CourseID.allCases {
            LearnResources.importLegacyProgress(for: course)
        }
        // `-route rust/chapter:ownership` abre um curso numa tela; `-route library`, as Boas-vindas.
        // Sem ele, o último curso aberto.
        if let route = launch.route {
            let parts = route.split(separator: "/", maxSplits: 1).map(String.init)
            current = parts.first.flatMap(CourseID.init(rawValue:)).flatMap { Courses.ids.contains($0) ? $0 : nil }
            // A tela só vale para o curso da rota; `-route foo/bar` não a deixa para o próximo.
            pendingRoute = current != nil && parts.count > 1 ? parts[1] : nil
        } else {
            current = defaults.string(forKey: Self.lastCourseKey).flatMap(CourseID.init(rawValue:)).flatMap { Courses.ids.contains($0) ? $0 : nil }
        }
    }

    var host: CourseHost? { current.map(host(for:)) }

    func host(for course: CourseID) -> CourseHost {
        if let open = hosts[course] { return open }
        let route = pendingRoute
        pendingRoute = nil
        let host = Courses.entry(course).open(language, route, launch)
        hosts[course] = host
        return host
    }

    func open(_ course: CourseID?) {
        current = course
        UserDefaults.standard.set(course?.rawValue, forKey: Self.lastCourseKey)
        if course == nil { refreshSummaries() }
    }

    func setLanguage(_ next: AppLanguage) {
        guard next != language else { return }
        language = next
        next.save()
        hosts.values.forEach { $0.setLanguage(next) }
        refreshSummaries()
    }

    func refreshSummaries() {
        var all: [CourseID: CourseSummary] = [:]
        for course in Courses.ids {
            all[course] = Courses.entry(course).summary(language)
        }
        summaries = all
    }

    var actions: LibraryActions {
        LibraryActions(open: { [weak self] in self?.open($0) })
    }

    func t(_ en: String, _ pt: String) -> String { language.t(en, pt) }

    /// Antes de sair, cada curso aberto fecha o que precisa (o PostgreSQL do SQL).
    func prepareToQuit() async {
        for host in hosts.values { await host.prepareToQuit() }
    }
}
