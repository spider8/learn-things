import Foundation
import LearnCore
import LearnUI
import Observation
import SQLCore

/// O que o app carrega uma vez: guia, exercícios, gravações dos laboratórios e o banco.
@MainActor
@Observable
final class AppModel {
    private(set) var language: AppLanguage
    private(set) var guide: Guide
    private(set) var book: ExerciseBook
    private(set) var labs: [String: LabRecording]
    let info: DatabaseInfo
    private(set) var catalog: Catalog
    let db: DatabaseService
    private(set) var progress: ProgressStore
    /// `-test starter`, `-test solution` ou `-test <arquivo.sql>` na linha de comando.
    private let launchTest = UserDefaults.standard.string(forKey: "test")
    /// Estado das telas do laboratório, dividido entre a tela e o painel lateral dela.
    let queryEditor: QueryEditorModel
    let planLab: PlanLab
    let concurrencyLab: ConcurrencyLab
    let schemaBrowser: SchemaBrowser
    /// Pedido de confirmação para restaurar o banco loja, vindo do menu ou da barra lateral.
    var confirmingStoreReset = false
    /// Pedido de confirmação para zerar o progresso, vindo do menu do app.
    var confirmingProgressReset = false
    private var sessions: [String: ExerciseSession] = [:]

    init(language lang: AppLanguage) {
        language = lang
        let content = Self.loadContent(for: lang)
        guide = content.guide
        book = content.book
        labs = content.labs
        let info: DatabaseInfo
        do {
            info = try DatabaseInfo.load(from: ResourceLocator.directory)
        } catch {
            fatalError("Missing database.json in \(ResourceLocator.directory.path): \(error)")
        }
        self.info = info
        catalog = Catalog(guide: content.guide, language: lang)
        db = DatabaseService(info: info, language: lang)
        // Com `-test`, o progresso vai para um arquivo temporário: a conferência não mexe no do aluno.
        progress = launchTest != nil
            ? ProgressStore(url: FileManager.default.temporaryDirectory.appendingPathComponent("learn-sql-\(UUID().uuidString).json"))
            : ProgressStore()
        queryEditor = QueryEditorModel(language: lang)
        planLab = PlanLab()
        concurrencyLab = ConcurrencyLab(language: lang)
        schemaBrowser = SchemaBrowser()
    }

    private static func loadContent(for lang: AppLanguage) -> (guide: Guide, book: ExerciseBook, labs: [String: LabRecording]) {
        let dir = ResourceLocator.content(lang)
        do {
            return (try Guide.load(from: dir), try ExerciseBook.load(from: dir), try LabRecording.loadAll(from: dir))
        } catch {
            fatalError("Missing app resources in \(dir.path): \(error)")
        }
    }

    /// Troca o idioma do app inteiro, na hora. Só o texto muda: o banco, o progresso e a tela
    /// aberta ficam como estão, porque ids e SQL são os mesmos nos dois idiomas.
    func setLanguage(_ newLanguage: AppLanguage) {
        guard newLanguage != language else { return }
        let content = Self.loadContent(for: newLanguage)
        ReaderRow.clearCache()
        BlockCache.clear()
        language = newLanguage
        guide = content.guide
        book = content.book
        labs = content.labs
        catalog = Catalog(guide: content.guide, language: newLanguage)
        for (id, session) in sessions {
            if let exercise = content.book.exercise(id: id) { session.setExercise(exercise) }
        }
        db.language = newLanguage
        queryEditor.setLanguage(newLanguage)
        concurrencyLab.setLanguage(newLanguage)
    }

    /// Com `-test`, a tela aberta por `-route` já aparece em uso assim que o banco sobe, para
    /// conferi-la sem clicar: num exercício, os testes rodam com aquele código; no editor, a
    /// consulta é executada; no lab de concorrência, `-test 4` anda quatro passos do roteiro.
    func runLaunchTest(on route: Route) async {
        guard let launchTest else { return }
        switch route {
        case .exercise(let id):
            guard let exercise = book.exercise(id: id) else { return }
            let session = session(for: exercise)
            switch launchTest {
            case "starter": session.resetToStarter()
            case "solution": session.loadSolution()
            default:
                guard let code = try? String(contentsOfFile: launchTest, encoding: .utf8) else { return }
                session.code = code
            }
            session.runTests()
        case .editor:
            await queryEditor.execute(progress.editor ?? QueryEditorModel.defaultText(for: language), db: db)
        case .concurrency:
            concurrencyLab.bind(db)
            for _ in 0..<(Int(launchTest) ?? 0) {
                // Um passo só sai quando o anterior respondeu ou ficou esperando um lock.
                for _ in 0..<40 where !concurrencyLab.canStep { try? await Task.sleep(for: .milliseconds(100)) }
                concurrencyLab.step()
            }
        default:
            break
        }
    }

    /// Volta o app ao estado de primeira abertura: código de exercícios e exemplos, testes,
    /// dicas, respostas, capítulos lidos, recentes e o texto do editor. As sessões abertas saem
    /// junto, senão o código que elas guardam em memória seria salvo de novo. O banco loja não
    /// muda: para ele há "Restaurar o banco loja…".
    func resetProgress() {
        sessions.values.forEach { $0.cancelPending() }
        sessions.removeAll()
        queryEditor.clearHistory()
        progress.resetAll()
    }

    func session(for exercise: Exercise) -> ExerciseSession {
        if let s = sessions[exercise.id] { return s }
        let s = ExerciseSession(exercise: exercise, app: self)
        sessions[exercise.id] = s
        return s
    }

    /// Capítulos com setup próprio rodam no schema deles, com a loja (public) atrás.
    func searchPath(forChapter id: String) -> String {
        info.setups[id] != nil ? "\(id), public" : "public"
    }

    func has(_ route: Route) -> Bool {
        switch route {
        case .chapter(let id): guide.chapter(id: id) != nil
        case .exercise(let id): book.exercise(id: id) != nil
        default: true
        }
    }

    /// Nome da tela e da seção onde ela fica, para a barra de navegação e os recentes.
    func title(of route: Route) -> String {
        switch route {
        case .welcome: language.t("Overview", "Visão geral")
        case .exercise(let id): book.exercise(id: id)?.title ?? ""
        case .chapter(let id): guide.chapter(id: id)?.title ?? ""
        default: catalog.item(for: route)?.item.title ?? ""
        }
    }

    func section(of route: Route) -> String? {
        switch route {
        case .welcome: nil
        case .exercise(let id):
            book.exercise(id: id).map { language.t("Exercises › ", "Exercícios › ") + book.modules[$0.module] }
        default: catalog.item(for: route)?.section.title
        }
    }

    /// Fração dos exercícios do playground resolvidos e capítulos lidos.
    var overallProgress: Double {
        let solved = book.exercises.filter { progress.progress($0.id).solved }.count
        let chapters = progress.state.visitedChapters.intersection(guide.chapters.map(\.id)).count
        let total = book.exercises.count + guide.chapters.count
        return total == 0 ? 0 : Double(solved + chapters) / Double(total)
    }
}
