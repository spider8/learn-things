import Foundation
import LearnCore
import LearnUI
import Observation
import GoCore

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

/// Se o Go da máquina já foi encontrado.
enum ToolchainState: Equatable {
    case searching
    case found(Toolchain)
    /// Nenhum `go`, ou só um mais velho que o `go.mod` do app aceita (`outdated`).
    case missing(outdated: Toolchain?)

    var toolchain: Toolchain? {
        if case .found(let toolchain) = self { toolchain } else { nil }
    }

    var isMissing: Bool {
        if case .missing = self { true } else { false }
    }
}

/// O que o app inteiro compartilha: o curso, o compilador, o progresso e a tela aberta.
@MainActor
@Observable
final class AppModel {
    private(set) var language: AppLanguage
    private(set) var course: Course
    let progress: ProgressStore
    let playground: Playground
    @ObservationIgnored private let resources: URL

    private(set) var toolchainState = ToolchainState.searching
    /// Existe enquanto há um `go` que serve; sem ele, nada compila.
    private(set) var runner: GoRunner?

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
            : ProgressStore(url: FileManager.default.temporaryDirectory.appendingPathComponent("learn-go-\(UUID().uuidString).json"))
        playground = Playground(progress: progress, language: language)
        // `-route go/playground` na linha de comando abre direto numa tela; senão, a última aberta.
        let saved = (requested ?? progress.lastRoute).flatMap(Route.init(key:))
        switch saved {
        case .chapter(let id) where course.chapter(id: id) == nil: route = .welcome
        case .exercise(let id) where course.exercise(id: id) == nil: route = .welcome
        default: route = saved ?? .welcome
        }
        playground.app = self
        Task { await findToolchain() }
    }

    /// Procura o `go`. `-toolchain missing` finge que ele não existe, e `-toolchain old` que ele
    /// é velho demais, para ver as telas de instalação sem desinstalar nada.
    func findToolchain() async {
        toolchainState = .searching
        let pretend = UserDefaults.standard.string(forKey: "toolchain")
        var found = pretend == "missing" ? nil : await Toolchain.locate()
        if pretend == "old", let real = found {
            found = Toolchain(go: real.go, version: "go version go1.21.6 darwin/arm64")
        }
        if let found, found.isSupported {
            toolchainState = .found(found)
            runner = GoRunner(toolchain: found, language: language)
        } else {
            toolchainState = .missing(outdated: found)
            runner = nil
        }
        if let launchTest {
            runAtLaunch(launchTest)
        }
    }

    /// `-test starter`, `-test solution` ou `-test <arquivo.go>`: num exercício, roda os testes com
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
        runner = toolchainState.toolchain.map { GoRunner(toolchain: $0, language: next) }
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

    var solvedCount: Int {
        course.exercises.filter { progress.progress($0.id).solved }.count
    }

    func solvedCount(in chapter: Chapter) -> Int {
        chapter.exercises.filter { progress.progress($0.id).solved }.count
    }
}
