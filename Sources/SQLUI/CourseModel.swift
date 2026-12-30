import Foundation
import LearnCore
import LearnUI
import Observation
import SQLCore
import SwiftUI

/// O que o curso carrega uma vez: guia, exercícios, gravações dos laboratórios e o banco.
@MainActor
@Observable
final class CourseModel {
    private(set) var language: AppLanguage
    private(set) var guide: Guide
    private(set) var book: ExerciseBook
    private(set) var labs: [String: LabRecording]
    let info: DatabaseInfo
    private(set) var catalog: Catalog
    let db: DatabaseService
    private(set) var progress: ProgressStore
    /// O diário de estudo: cada curso conta as dicas, as soluções abertas, os acertos e os erros.
    let study: CourseStudy
    /// `-test starter`, `-test solution`, `-test <arquivo.sql>` ou `-test <n>` na linha de comando.
    private let launchTest: String?
    /// Estado das telas do laboratório, dividido entre a tela e o painel lateral dela.
    let queryEditor: QueryEditorModel
    let planLab: PlanLab
    let concurrencyLab: ConcurrencyLab
    let schemaBrowser: SchemaBrowser
    /// Pedido de confirmação para restaurar o banco loja, vindo do menu ou da barra lateral.
    var confirmingStoreReset = false
    /// Em que pé está a última restauração do banco loja, para a faixa embaixo da janela.
    private(set) var storeReset: StoreReset?
    /// Pedido de confirmação para zerar o progresso, vindo do menu do app.
    var confirmingProgressReset = false
    /// Os grupos de exercícios abertos na barra lateral. Trocar de curso refaz a barra, e no `@State` dela eles
    /// voltavam fechados.
    var openModules: Set<Int> = [0]
    private var sessions: [String: ExerciseSession] = [:]

    /// `db`: um banco já aberto, nos testes que usam as telas com o servidor deles. O progresso também é só do teste.
    init(language lang: AppLanguage, launchTest: String?, study: CourseStudy, db ready: DatabaseService? = nil) throws {
        language = lang
        self.launchTest = launchTest
        self.study = study
        let content = try Content(lang)
        guide = content.guide
        book = content.book
        labs = content.labs
        let info: DatabaseInfo
        do {
            info = try DatabaseInfo.load(from: ResourceLocator.directory)
        } catch {
            throw CourseResourceError(ResourceLocator.directory, error)
        }
        self.info = info
        catalog = Catalog(guide: content.guide, language: lang)
        db = ready ?? DatabaseService(info: info, language: lang)
        progress = launchTest != nil || ready != nil
            ? ProgressStore(url: LearnResources.testProgressURL(for: .sql))
            : ProgressStore()
        queryEditor = QueryEditorModel(language: lang)
        planLab = PlanLab()
        concurrencyLab = ConcurrencyLab(language: lang, content: content.concurrency)
        schemaBrowser = SchemaBrowser()
    }

    /// O que muda com o idioma: guia, exercícios, gravações dos laboratórios e o texto do
    /// laboratório de concorrência.
    private struct Content {
        let guide: Guide
        let book: ExerciseBook
        let labs: [String: LabRecording]
        let concurrency: ConcurrencyContent

        init(_ lang: AppLanguage) throws {
            let dir = ResourceLocator.content(lang)
            do {
                guide = try Guide.load(from: dir)
                book = try ExerciseBook.load(from: dir)
                labs = try LabRecording.loadAll(from: dir)
                concurrency = try ConcurrencyContent.load(from: dir)
            } catch {
                throw CourseResourceError(dir, error)
            }
        }
    }

    /// Troca o idioma do curso inteiro, na hora. Só o texto muda: o banco, o progresso e a tela
    /// aberta ficam como estão, porque ids e SQL são os mesmos nos dois idiomas.
    /// O capítulo lido: ao chegar ao fim dele ou pelo ✓. Também conta ao histórico de estudo.
    func isRead(_ chapter: String) -> Bool { progress.state.visitedChapters.contains(chapter) }

    /// Os capítulos e os exercícios de prática, na ordem da barra lateral.
    var path: [CourseStep] {
        guide.ordered.map { CourseStep(key: Route.chapter($0.id).key, title: $0.title) }
            + book.exercises.map { CourseStep(key: Route.exercise($0.id).key, title: $0.title) }
    }

    func setChapterRead(_ id: String, _ read: Bool) {
        progress.setRead(id, read)
        if read { study.read(Route.chapter(id).key) }
    }

    func setLanguage(_ newLanguage: AppLanguage) {
        // Sem o conteúdo do outro idioma, o curso fica no atual, como os outros cursos.
        guard newLanguage != language, let content = try? Content(newLanguage) else { return }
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
        concurrencyLab.setLanguage(newLanguage, content: content.concurrency)
    }

    /// Com `-test`, a tela aberta por `-route` já aparece em uso assim que o banco sobe, para
    /// conferi-la sem clicar: num exercício, os testes rodam com aquele código; no editor, a
    /// consulta (a do arquivo, com `-test consulta.sql`) é executada, e `-test explain` a mede; no
    /// plano, `-test consulta.sql` mede a do arquivo; no lab de concorrência, `-test 4` anda quatro
    /// passos do roteiro; no esquema, `-test pedidos` mostra os dados da tabela, `-test c03`, as
    /// tabelas do capítulo, e `-test diagram`, o diagrama.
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
            if let sql = try? String(contentsOfFile: launchTest, encoding: .utf8) { progress.editor = sql }
            let sql = progress.editor ?? QueryEditorModel.defaultText(for: language)
            if launchTest == "explain" { await queryEditor.explain(sql, db: db) } else { await queryEditor.execute(sql, db: db) }
        case .plan:
            guard let sql = try? String(contentsOfFile: launchTest, encoding: .utf8) else { return }
            progress.planQuery = sql
            await planLab.execute(sql, db: db, language: language)
        case .schema:
            if let tab = SchemaBrowser.Tab(rawValue: launchTest) {
                schemaBrowser.tab = tab
            } else if info.storeTables.contains(where: { $0.name == launchTest }) {
                schemaBrowser.show(SchemaBrowser.store)
                schemaBrowser.selection = launchTest
                // A primeira leitura descarta as amostras de antes; a tela também a pede.
                await schemaBrowser.load(db)
                await schemaBrowser.loadSample(launchTest, db)
            } else if info.setups[launchTest] != nil {
                schemaBrowser.show(launchTest)
            }
        case .concurrency:
            concurrencyLab.bind(db)
            // O banco que acabou de subir zera o roteiro na próxima atualização da tela, e levaria o
            // primeiro passo junto.
            try? await Task.sleep(for: .milliseconds(500))
            for _ in 0..<(Int(launchTest) ?? 0) {
                // Um passo só sai quando o anterior respondeu ou ficou esperando um lock.
                for _ in 0..<40 where !concurrencyLab.canStep { try? await Task.sleep(for: .milliseconds(100)) }
                concurrencyLab.step()
            }
        default:
            break
        }
    }

    /// Volta o curso ao estado de primeira abertura: código de exercícios e exemplos, testes,
    /// dicas, respostas, capítulos lidos, recentes e o texto do editor. As sessões abertas saem
    /// junto, senão o código que elas guardam em memória seria salvo de novo. O banco loja não
    /// muda: para ele há "Restaurar o banco loja…".
    func resetProgress() {
        sessions.values.forEach { $0.cancelPending() }
        sessions.removeAll()
        guideReview = nil
        queryEditor.clearHistory()
        progress.resetAll()
        progress.flush()
        study.progressWasReset()
    }

    /// O exercício aberto está sempre à vista na barra lateral.
    func showModule(of route: Route) {
        if case .exercise(let id) = route, let exercise = book.exercise(id: id) { openModules.insert(exercise.module) }
    }

    enum StoreReset { case running, done }

    func resetStore() async {
        guard storeReset != .running else { return }
        storeReset = .running
        await db.resetStore()
        // Uma falha aqui é a do servidor inteiro, e a faixa dele a conta.
        guard db.isReady else { return storeReset = nil }
        queryEditor.clearOutput()
        concurrencyLab.reset(restore: false)
        storeReset = .done
        AccessibilityNotification.Announcement(language.t("The loja database was reset.", "O banco loja foi restaurado.")).post()
        try? await Task.sleep(for: .seconds(5))
        if storeReset == .done { storeReset = nil }
    }

    /// Um exercício do guia refeito na revisão do dia. O cartão dele fica no capítulo e guarda o
    /// estado na própria view, então o código da revisão mora aqui, à parte do progresso.
    private(set) var guideReview: GuideReview?

    func beginGuideReview(_ exercise: GuideExercise, run: ReviewRun) {
        guideReview = GuideReview(run: run, code: exercise.starter)
    }

    func endGuideReview() { guideReview = nil }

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

    /// Os capítulos com tabelas próprias, na ordem do guia.
    var chaptersWithTables: [Chapter] { guide.chapters.filter { info.setups[$0.id] != nil } }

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
        case .overview: language.t("Overview", "Visão geral")
        case .exercise(let id): book.exercise(id: id)?.title ?? ""
        case .chapter(let id): guide.chapter(id: id)?.title ?? ""
        default: catalog.item(for: route)?.item.title ?? ""
        }
    }

    func section(of route: Route) -> String? {
        let parts = sectionParts(of: route)
        return parts.isEmpty ? nil : parts.joined(separator: " › ")
    }

    /// Partes do caminho até a tela, sem separador embutido, para a barra desenhar um chevron
    /// igual entre todos os níveis.
    func sectionParts(of route: Route) -> [String] {
        switch route {
        case .overview: []
        case .exercise(let id):
            book.exercise(id: id).map { [language.t("Exercises", "Exercícios"), book.modules[$0.module]] } ?? []
        default:
            catalog.item(for: route).map { [$0.section.title] } ?? []
        }
    }

    /// Exercícios da prática resolvidos.
    var practiceTally: (done: Int, total: Int) {
        tally(book.exercises.map(\.id))
    }

    /// Exercícios dentro dos capítulos resolvidos ou, nos de conferência manual, marcados como feitos.
    var guideTally: (done: Int, total: Int) {
        tally(guide.chapters.flatMap { $0.exercises.map(\.id) })
    }

    private func tally(_ ids: [String]) -> (done: Int, total: Int) {
        (ids.filter { progress.progress($0).solved }.count, ids.count)
    }
}

@MainActor
@Observable
final class GuideReview {
    let run: ReviewRun
    var code: String
    var hintsShown = 0

    init(run: ReviewRun, code: String) {
        self.run = run
        self.code = code
    }
}
