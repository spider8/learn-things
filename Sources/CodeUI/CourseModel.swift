import Foundation
import LearnCore
import LearnUI
import Observation
import CodeCore

/// As telas de um curso de programação.
package enum Route: Hashable {
    /// A Visão geral. A chave continua "welcome": é a gravada no progresso e a do `-route`.
    case overview
    case playground
    case chapter(String)
    case exercise(String)

    /// Como a tela fica salva no progresso e como se pede por `-route`.
    var key: String {
        switch self {
        case .overview: "welcome"
        case .playground: "playground"
        case .chapter(let id): "chapter:" + id
        case .exercise(let id): "exercise:" + id
        }
    }

    init?(key: String) {
        switch key {
        case "welcome": self = .overview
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
    /// Achou a ferramenta, mas sem `prerequisite` ela não roda nada.
    case blocked(any CodeToolchain, Prerequisite)

    /// A ferramenta pronta para rodar código; nunca a de `.blocked`.
    package var toolchain: (any CodeToolchain)? {
        if case .found(let toolchain) = self { toolchain } else { nil }
    }

    /// Não há com o que rodar código: falta a ferramenta ou o que ela precisa.
    package var isMissing: Bool {
        switch self {
        case .missing, .blocked: true
        case .searching, .found: false
        }
    }
}

/// O que o curso inteiro compartilha: o conteúdo, a ferramenta, o progresso e a tela aberta.
@MainActor
@Observable
package final class CourseModel {
    package let spec: CourseSpec
    package private(set) var language: AppLanguage
    package private(set) var course: Course
    package let progress: ProgressStore
    /// O diário de estudo: cada curso conta as dicas, as soluções abertas, os acertos e os erros.
    let study: CourseStudy
    package let playground: any CoursePlayground
    @ObservationIgnored private let resources: URL?
    @ObservationIgnored private let progressURL: (AppLanguage) -> URL

    package private(set) var toolchainState = ToolchainState.searching
    private(set) var lookingAgain = false
    /// Quando o último Procurar de novo terminou sem achar.
    private(set) var stillMissingAt: Date?

    /// O que falta para rodar código, numa frase; nil com a ferramenta pronta ou ainda na procura.
    package var missingTool: String? {
        switch toolchainState {
        case .searching, .found: nil
        case .missing(nil): spec.missing(language)
        case .missing: t("The installed \(spec.name) is too old", "O \(spec.name) instalado é velho demais")
        case .blocked(_, let prerequisite): prerequisite.title(language)
        }
    }
    /// Existe enquanto há uma ferramenta que serve; sem ela, nada roda.
    package private(set) var runner: (any CodeRunner)?

    /// O código de um bloco de algum capítulo, como veio no curso.
    package func isChapterExample(_ code: String) -> Bool {
        course.chapters.contains { spec.language.examples(in: $0.text).contains { $0.editable == code } }
    }

    package var route: Route {
        didSet { progress.lastRoute = route.key }
    }

    /// O título escolhido no painel de um capítulo; a leitura rola até ele.
    var readingJump: String?

    /// O bloco que abre já em Etapas (`-view stages`), assim que houver com o que rodar.
    var stagesAtLaunch: CodeExample?
    @ObservationIgnored private var pendingStages: CodeExample?
    /// O bloco cujas etapas acabaram de aparecer na abertura; a leitura rola até ele, porque o
    /// título da seção pode estar bem acima e deixar as etapas fora da janela.
    var stagesJump: CodeExample?

    /// Pedido de confirmação para zerar o progresso, vindo do menu do app.
    var confirmingReset = false

    /// Uma sessão por exercício, para o resultado dos testes sobreviver à troca de tela.
    @ObservationIgnored private var sessions: [String: ExerciseSession] = [:]
    @ObservationIgnored private let launch: LaunchOptions

    package var engine: any CodeLanguage { spec.language }

    init(spec: CourseSpec, language: AppLanguage, route requested: String?, launch: LaunchOptions, study: CourseStudy, resources: URL? = nil) throws {
        let course: Course
        do {
            course = try spec.language.loadCourse(language, from: resources)
        } catch {
            throw CourseResourceError(resources ?? spec.language.format.resources, error)
        }
        self.spec = spec
        self.course = course
        self.language = language
        self.resources = resources
        self.launch = launch
        self.study = study
        // Com `-test`, os mesmos dois arquivos noutra pasta: um só esconderia o que se perde na troca de idioma.
        let folder = launch.test.map { _ in LearnResources.testProgressURL(for: spec.id).deletingPathExtension() }
        progressURL = { language in
            let url = ProgressStore.defaultURL(for: spec.id, language: language)
            return folder.map { $0.appendingPathComponent(url.lastPathComponent) } ?? url
        }
        progress = ProgressStore(url: progressURL(language), course: spec.id)
        playground = spec.makePlayground(progress, language)
        // `-route rust/playground` na linha de comando abre direto numa tela; senão, a última aberta.
        let saved = (requested ?? progress.lastRoute).flatMap(Route.init(key:))
        switch saved {
        case .chapter(let id) where course.chapter(id: id) == nil: route = .overview
        case .exercise(let id) where course.exercise(id: id) == nil: route = .overview
        default: route = saved ?? .overview
        }
        // `-anchor <título>` abre o capítulo já rolado até essa seção.
        readingJump = launch.anchor
        playground.app = self
        if launch.view == "stages" { findLongestPipeline() }
        Task { await findToolchain() }
    }

    /// `-view stages`: o pipeline mais longo do capítulo aberto, e a seção dele para a leitura rolar.
    private func findLongestPipeline() {
        guard let chapter = currentChapter, let found = Self.longestPipeline(in: chapter.text, engine: engine) else { return }
        pendingStages = found.example
        readingJump = found.heading
    }

    /// O bloco que roda e termina no pipeline de mais etapas, com o título da seção em que está. Os
    /// capítulos constroem um pipeline etapa por etapa, e o primeiro bloco costuma ter só duas.
    static func longestPipeline(in text: String, engine: any CodeLanguage) -> (example: CodeExample, heading: String?)? {
        var heading: String?
        var longest: (example: CodeExample, heading: String?)?
        for block in MarkdownText.blocks(text) {
            if case .heading(let text) = block { heading = text }
            guard case .code(let info, let body) = block else { continue }
            let example = engine.example(info: info, body: body)
            guard example.runnable, let stages = example.pipeline?.stages.count else { continue }
            if stages > longest?.example.pipeline?.stages.count ?? 0 { longest = (example, heading) }
        }
        return longest
    }

    /// Procura a ferramenta. `-toolchain missing` finge que ela não existe, para ver as telas de
    /// instalação sem desinstalar nada; cada curso pode fingir outros estados (`spec.pretend`).
    package func findToolchain() async {
        var search = launch.toolchain == "missing"
            ? ToolchainSearch.missing(outdated: nil) : await engine.findToolchain()
        if case .found(let found) = search, let pretended = spec.pretend(found, launch) {
            search = pretended
        }
        switch search {
        case .found(let found):
            if let prerequisite = spec.prerequisite(found) {
                toolchainState = .blocked(found, prerequisite)
                runner = nil
            } else {
                toolchainState = .found(found)
                runner = found.runner(language: language)
            }
        case .missing(let outdated):
            toolchainState = .missing(outdated: outdated)
            runner = nil
        }
        if runner != nil, let pending = pendingStages {
            pendingStages = nil
            stagesAtLaunch = pending
        }
        if let test = launch.test {
            runAtLaunch(test)
        }
    }

    /// O botão Procurar de novo. O estado de antes vale até a resposta, para o cartão que tem o botão
    /// não sumir, e a procura dura o bastante para se ver que ela aconteceu.
    func lookAgain() async {
        guard !lookingAgain else { return }
        lookingAgain = true
        try? await Task.sleep(for: .milliseconds(500))
        await findToolchain()
        lookingAgain = false
        stillMissingAt = toolchainState.isMissing ? Date() : nil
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
        case .overview, .chapter:
            break
        }
    }

    package func t(_ en: String, _ pt: String) -> String { language.t(en, pt) }

    /// Troca o idioma na hora, sem reabrir: outro curso, outro arquivo de progresso (o código do
    /// aluno é escrito sobre o arquivo inicial de um idioma), as mensagens do runner e o Rascunho.
    /// A tela aberta continua a mesma, porque os ids são os mesmos nos dois idiomas.
    func setLanguage(_ next: AppLanguage) {
        guard next != language, let nextCourse = try? engine.loadCourse(next, from: resources) else { return }
        let left = sessions
        left.values.forEach { $0.cancelPending() }
        sessions.removeAll()
        // Se é um exemplo de capítulo só se sabe com o curso do idioma dele.
        let carriesWork = !playground.holdsOnlyAnExample
        language = next
        course = nextCourse
        progress.switchFile(to: progressURL(next))
        progress.lastRoute = route.key
        runner = toolchainState.toolchain?.runner(language: next)
        playground.reload(language: next, carriesWork: carriesWork)
        readingJump = nil
        for (id, old) in left where old.isUnfinished {
            if let exercise = course.exercise(id: id) { session(exercise).takeOver(from: old) }
        }
    }

    /// Volta o curso ao estado de primeira abertura. As sessões abertas saem junto, senão o código
    /// que elas guardam em memória seria salvo de novo.
    func resetProgress() {
        sessions.values.forEach { $0.cancelPending() }
        sessions.removeAll()
        route = .overview
        progress.resetAll()
        playground.reset()
        progress.flush()
        study.progressWasReset()
    }

    /// Refaz um exercício com corretor na revisão do dia.
    func review(_ id: String, run: ReviewRun) {
        guard let exercise = course.exercise(id: id), exercise.kind != .predict else { return }
        session(exercise).beginReview(run)
        route = .exercise(id)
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

    /// O capítulo a ler antes do próximo exercício: um anterior que ficou sem leitura ou o dele. Quem
    /// já mexeu no exercício continua nele.
    var nextReading: Chapter? {
        guard let next = nextExercise, progress.progress(next.id).code == nil,
              let end = course.chapters.firstIndex(where: { $0.id == next.chapter }) else { return nil }
        return course.chapters[...end].first { !progress.isRead($0.id) }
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

    /// "3 de 11" ou "2 de 8", para o contador discreto na barra de leitura.
    func chapterPosition(_ chapter: Chapter) -> String {
        switch chapter.part {
        case .course: t("\(chapter.number) of \(course.lessons.count)", "\(chapter.number) de \(course.lessons.count)")
        case .guide: t("\(chapter.number) of \(course.guides.count)", "\(chapter.number) de \(course.guides.count)")
        }
    }

    /// Leituras e exercícios na ordem da barra lateral.
    var path: [CourseStep] {
        course.chapters.flatMap { chapter in
            [CourseStep(key: Route.chapter(chapter.id).key, title: chapter.title)]
                + chapter.exercises.map { CourseStep(key: Route.exercise($0.id).key, title: $0.title) }
        }
    }

    var steps: CourseSteps? { CourseSteps(path, at: route.key) }

    func open(step key: String) { Route(key: key).map { route = $0 } }

    func previousChapter(before chapter: Chapter) -> Chapter? {
        let all = course.chapters
        guard let i = all.firstIndex(of: chapter), i > 0 else { return nil }
        return all[i - 1]
    }

    func nextChapter(after chapter: Chapter) -> Chapter? {
        let all = course.chapters
        guard let i = all.firstIndex(of: chapter), i + 1 < all.count else { return nil }
        return all[i + 1]
    }

    var solvedCount: Int {
        course.exercises.filter { progress.progress($0.id).solved }.count
    }

    func readCount(_ chapters: [Chapter]) -> Int { chapters.count { progress.isRead($0.id) } }

    func solvedCount(in chapter: Chapter) -> Int {
        chapter.exercises.filter { progress.progress($0.id).solved }.count
    }
}
