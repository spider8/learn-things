import Foundation
import LearnCore
import LearnUI
import Observation
import ShellCore

/// As telas do app.
enum Route: Hashable {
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

/// O que o app inteiro compartilha: o curso, o shell, o progresso e a tela aberta.
@MainActor
@Observable
final class AppModel {
    private(set) var language: AppLanguage
    private(set) var course: Course
    let progress: ProgressStore
    let playground: Playground
    @ObservationIgnored private let resources: URL

    /// O bash e o ShellCheck da máquina; nil enquanto a procura não terminou.
    private(set) var shell: ShellInfo?
    /// O `/bin/bash` existe em todo Mac: o runner está pronto desde a abertura, e ganha o
    /// ShellCheck quando a procura o encontra.
    private(set) var runner: ShellRunner

    var route: Route {
        didSet { progress.lastRoute = route.key }
    }

    /// O título escolhido no painel de um capítulo; a leitura rola até ele.
    var readingJump: String?

    /// Pedido de confirmação para zerar o progresso, vindo do menu do app.
    var confirmingReset = false

    /// Uma sessão por exercício, para o resultado dos testes sobreviver à troca de tela.
    @ObservationIgnored private var sessions: [String: ExerciseSession] = [:]
    @ObservationIgnored private let launchTest: String?

    init(language: AppLanguage, route requested: String?, resources: URL = Course.resourceDirectory) {
        let course: Course
        do {
            course = try Course.load(from: resources, language: language)
        } catch {
            fatalError("Recursos do app faltando em \(resources.path): \(error)")
        }
        self.course = course
        self.language = language
        self.resources = resources
        // Com `-test`, o progresso vai para um arquivo temporário: a conferência não mexe no do aluno.
        launchTest = UserDefaults.standard.string(forKey: "test")
        progress = launchTest == nil
            ? ProgressStore(url: ProgressStore.defaultURL(for: language))
            : ProgressStore(url: FileManager.default.temporaryDirectory.appendingPathComponent("learn-shell-\(UUID().uuidString).json"))
        playground = Playground(progress: progress, language: language)
        // `-route shell/playground` na linha de comando abre direto numa tela; senão, a última aberta.
        let saved = (requested ?? progress.lastRoute).flatMap(Route.init(key:))
        switch saved {
        case .chapter(let id) where course.chapter(id: id) == nil: route = .welcome
        case .exercise(let id) where course.exercise(id: id) == nil: route = .welcome
        default: route = saved ?? .welcome
        }
        runner = ShellRunner(language: language)
        // `-anchor <título>` abre o capítulo já rolado até essa seção.
        readingJump = UserDefaults.standard.string(forKey: "anchor")
        playground.app = self
        Task { await findShell() }
    }

    /// Lê a versão do bash e procura o ShellCheck. `-shellcheck missing` finge que ele não
    /// está instalado, para ver o Rascunho sem ele.
    func findShell() async {
        var found = await ShellInfo.detect()
        if UserDefaults.standard.string(forKey: "shellcheck") == "missing" {
            found = ShellInfo(bashVersion: found.bashVersion, shellcheck: nil, shellcheckVersion: nil)
        }
        shell = found
        runner = ShellRunner(language: language, shellcheck: found.shellcheck)
        if let launchTest {
            runAtLaunch(launchTest)
        }
    }

    /// `-test starter`, `-test solution` ou `-test <arquivo.sh>`: num exercício, roda os testes com
    /// aquele código (numa previsão, responde); no Rascunho, executa o que estiver no editor. Serve para conferir as telas
    /// de resultado sem clicar.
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
            if what != "starter", what != "solution", let code = try? String(contentsOfFile: what, encoding: .utf8) {
                playground.code = code
            }
            playground.run()
        case .welcome, .chapter:
            break
        }
    }

    func t(_ en: String, _ pt: String) -> String { language.t(en, pt) }

    /// Troca o idioma na hora, sem reabrir: outro curso, outro arquivo de progresso (o código do
    /// aluno é escrito sobre o arquivo inicial de um idioma), as mensagens do runner e o Rascunho.
    /// A tela aberta continua a mesma, porque os ids são os mesmos nos dois idiomas.
    func setLanguage(_ next: AppLanguage) {
        guard next != language, let nextCourse = try? Course.load(from: resources, language: next) else { return }
        sessions.values.forEach { $0.cancelPending() }
        sessions.removeAll()
        language = next
        course = nextCourse
        if launchTest == nil {
            progress.switchFile(to: ProgressStore.defaultURL(for: next))
            progress.lastRoute = route.key
        }
        runner = ShellRunner(language: next, shellcheck: shell?.shellcheck)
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
