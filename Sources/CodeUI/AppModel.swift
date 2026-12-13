import Foundation
import LearnCore
import LearnUI
import Observation
import CodeCore

/// As telas do app.
package enum Route: Hashable {
    case welcome
    case playground
    case chapter(String)
    case exercise(String)

    /// Como a tela fica salva no progresso e como se pede por `-route`.
    var key: String {
        switch self {
        case .welcome: "welcome"
        case .playground: "playground"
        case .chapter(let id): "chapter:" + id
        case .exercise(let id): "exercise:" + id
        }
    }

    init?(key: String) {
        switch key {
        case "welcome": self = .welcome
        case "playground": self = .playground
        default:
            if key.hasPrefix("chapter:") {
                self = .chapter(String(key.dropFirst("chapter:".count)))
            } else if key.hasPrefix("exercise:") {
                self = .exercise(String(key.dropFirst("exercise:".count)))
            } else {
                return nil
            }
        }
    }
}

/// Se a ferramenta da linguagem (o `rustc`, o `go`, o `bash`) já foi encontrada.
package enum ToolchainState {
    case searching
    case found(any CodeToolchain)
    /// Nenhuma, ou só uma mais velha do que o curso aceita (`outdated`).
    case missing(outdated: (any CodeToolchain)?)

    package var toolchain: (any CodeToolchain)? {
        if case .found(let toolchain) = self { toolchain } else { nil }
    }

    package var isMissing: Bool {
        if case .missing = self { true } else { false }
    }
}

/// O que o app inteiro compartilha: o curso, a ferramenta, o progresso e a tela aberta.
@MainActor
@Observable
package final class AppModel {
    package let spec: CourseSpec
    package private(set) var language: AppLanguage
    package private(set) var course: Course
    package let progress: ProgressStore
    package let playground: any CoursePlayground
    @ObservationIgnored private let resources: URL?

    package private(set) var toolchainState = ToolchainState.searching
    /// Existe enquanto há uma ferramenta que serve; sem ela, nada roda.
    package private(set) var runner: (any CodeRunner)?

    package var route: Route {
        didSet { progress.lastRoute = route.key }
    }

    /// O título escolhido no painel de um capítulo; a leitura rola até ele.
    var readingJump: String?

    /// Pedido de confirmação para zerar o progresso, vindo do menu do app.
    var confirmingReset = false

    /// Uma sessão por exercício, para o resultado dos testes sobreviver à troca de tela.
    @ObservationIgnored private var sessions: [String: ExerciseSession] = [:]
    @ObservationIgnored private let launchTest: String?

    package var engine: any CodeLanguage { spec.language }

    init(spec: CourseSpec, language: AppLanguage, route requested: String?, resources: URL? = nil) {
        let course: Course
        do {
            course = try spec.language.loadCourse(language, from: resources)
        } catch {
            fatalError("Recursos do curso \(spec.name) faltando: \(error)")
        }
        self.spec = spec
        self.course = course
        self.language = language
        self.resources = resources
        // Com `-test`, o progresso vai para um arquivo temporário: a conferência não mexe no do aluno.
        launchTest = UserDefaults.standard.string(forKey: "test")
        progress = launchTest == nil
            ? ProgressStore(url: ProgressStore.defaultURL(for: spec.id, language: language))
            : ProgressStore(url: FileManager.default.temporaryDirectory.appendingPathComponent("learn-\(spec.id.rawValue)-\(UUID().uuidString).json"))
        playground = spec.makePlayground(progress, language)
        // `-route rust/playground` na linha de comando abre direto numa tela; senão, a última aberta.
        let saved = (requested ?? progress.lastRoute).flatMap(Route.init(key:))
        switch saved {
        case .chapter(let id) where course.chapter(id: id) == nil: route = .welcome
        case .exercise(let id) where course.exercise(id: id) == nil: route = .welcome
        default: route = saved ?? .welcome
        }
        // `-anchor <título>` abre o capítulo já rolado até essa seção.
        readingJump = UserDefaults.standard.string(forKey: "anchor")
        playground.app = self
        Task { await findToolchain() }
    }

    /// Procura a ferramenta. `-toolchain missing` finge que ela não existe, para ver as telas de
    /// instalação sem desinstalar nada; cada curso pode fingir outros estados (`spec.pretend`).
    package func findToolchain() async {
        toolchainState = .searching
        var search = UserDefaults.standard.string(forKey: "toolchain") == "missing"
            ? ToolchainSearch.missing(outdated: nil) : await engine.findToolchain()
        if case .found(let found) = search, let pretended = spec.pretend(found) {
            search = pretended
        }
        switch search {
        case .found(let found):
            toolchainState = .found(found)
            runner = found.runner(language: language)
        case .missing(let outdated):
            toolchainState = .missing(outdated: outdated)
            runner = nil
        }
        if let launchTest {
            runAtLaunch(launchTest)
        }
    }

    /// `-test starter`, `-test solution` ou `-test <arquivo>`: num exercício, roda os testes com
    /// aquele código (numa previsão, responde); no Rascunho, executa o que estiver no editor.
    /// Serve para conferir as telas de resultado sem clicar.
    private func runAtLaunch(_ what: String) {
        switch route {
        case .exercise:
            guard let exercise = currentExercise else { return }
            let session = session(exercise)
            // Numa previsão, `solution` responde a opção certa e `starter`, a primeira errada.
            if let prediction = exercise.prediction {
                session.choice = what == "solution" ? prediction.answer : prediction.options.first { $0.id != prediction.answer }?.id
                session.answer()
                return
            }
            switch what {
            case "starter": session.code = exercise.starter
            case "solution": session.loadSolution()
            default: if let code = try? String(contentsOfFile: what, encoding: .utf8) { session.code = code }
            }
            session.runTests()
        case .playground:
            playground.runAtLaunch(what == "starter" || what == "solution" ? nil : try? String(contentsOfFile: what, encoding: .utf8))
        case .welcome, .chapter:
            break
        }
    }

    package func t(_ en: String, _ pt: String) -> String { language.t(en, pt) }

    /// Troca o idioma na hora, sem reabrir: outro curso, outro arquivo de progresso (o código do
    /// aluno é escrito sobre o arquivo inicial de um idioma), as mensagens do runner e o Rascunho.
    /// A tela aberta continua a mesma, porque os ids são os mesmos nos dois idiomas.
    func setLanguage(_ next: AppLanguage) {
        guard next != language, let nextCourse = try? engine.loadCourse(next, from: resources) else { return }
        sessions.values.forEach { $0.cancelPending() }
        sessions.removeAll()
        language = next
        course = nextCourse
        if launchTest == nil {
            progress.switchFile(to: ProgressStore.defaultURL(for: spec.id, language: next))
            progress.lastRoute = route.key
        }
        runner = toolchainState.toolchain?.runner(language: next)
        playground.reload(language: next)
        readingJump = nil
    }

    /// Volta o app ao estado de primeira abertura. As sessões abertas saem junto, senão o código
    /// que elas guardam em memória seria salvo de novo.
    func resetProgress() {
        sessions.values.forEach { $0.cancelPending() }
        sessions.removeAll()
        route = .welcome
        progress.resetAll()
        playground.reset()
    }

    func session(_ exercise: Exercise) -> ExerciseSession {
        if let open = sessions[exercise.id] { return open }
        let session = ExerciseSession(exercise: exercise, app: self)
        sessions[exercise.id] = session
        return session
    }

    var currentChapter: Chapter? {
        switch route {
        case .chapter(let id): course.chapter(id: id)
        case .exercise(let id): course.exercise(id: id).flatMap { course.chapter(id: $0.chapter) }
        default: nil
        }
    }

    var currentExercise: Exercise? {
        guard case .exercise(let id) = route else { return nil }
        return course.exercise(id: id)
    }

    /// O próximo exercício a fazer: o primeiro que ainda não passou em tudo.
    var nextExercise: Exercise? {
        course.exercises.first { !progress.progress($0.id).solved }
    }

    /// "Capítulo 3 de 11" ou "Guia a fundo 2 de 8", no alto da página e nos cartões.
    func eyebrow(_ chapter: Chapter) -> String {
        switch chapter.part {
        case .course: t("Chapter \(chapter.number) of \(course.lessons.count)", "Capítulo \(chapter.number) de \(course.lessons.count)")
        case .guide: t("Deep guide \(chapter.number) of \(course.guides.count)", "Guia a fundo \(chapter.number) de \(course.guides.count)")
        }
    }

    /// "Capítulo 3" ou "Guia 2", no caminho da barra e na barra lateral.
    func shortName(_ chapter: Chapter) -> String {
        switch chapter.part {
        case .course: t("Chapter \(chapter.number)", "Capítulo \(chapter.number)")
        case .guide: t("Guide \(chapter.number)", "Guia \(chapter.number)")
        }
    }

    var solvedCount: Int {
        course.exercises.filter { progress.progress($0.id).solved }.count
    }

    func solvedCount(in chapter: Chapter) -> Int {
        chapter.exercises.filter { progress.progress($0.id).solved }.count
    }
}
