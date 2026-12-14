import LearnCore
import LearnUI
import SwiftUI
import CodeCore

/// Um curso de programação dentro do Learn Things: as telas comuns com o que o curso declara.
package enum CodeCourse {
    package static func entry(_ id: CourseID, spec: @escaping @MainActor @Sendable () -> CourseSpec) -> CourseEntry {
        CourseEntry(id: id, open: { language, route, launch, study in
            UnavailableCourseHost.open(id, language: language) { try CodeHost(spec: spec(), language: language, route: route, launch: launch, study: study) }
        }, summary: { summary(id, $0) }, seed: { StudySeed.read(id, under: "exercises") }, items: { language in
            (try? Course.studyItems(from: LearnResources.directory(for: id), language: language)) ?? []
        }, reviewDeck: { PredictionDeck(spec: spec(), language: $0) }, search: { language in
            (try? Course.searchDocuments(from: LearnResources.directory(for: id), language: language)) ?? []
        }, places: { places(id, $0) })
    }

    static func places(_ course: CourseID, _ language: AppLanguage) -> [CoursePlace] {
        let fixed = [
            CoursePlace(route: Route.overview.key, title: language.t("Overview", "Visão geral")),
            CoursePlace(route: Route.playground.key, title: language.t("Playground", "Rascunho")),
        ]
        return fixed + ((try? Course.places(from: LearnResources.directory(for: course), language: language)) ?? [])
    }

    /// Lê o índice dos capítulos e, do exercício seguinte, só o título.
    static func summary(_ course: CourseID, _ language: AppLanguage) -> CourseSummary {
        let unit = language.t("exercises", "exercícios")
        let resources = LearnResources.directory(for: course)
        guard let ids = try? Course.exerciseIDs(from: resources, language: language) else {
            return CourseSummary(done: 0, total: 0, unit: unit)
        }
        let tally = ProgressTally(items: ids, progressFile: ProgressStore.defaultURL(for: course, language: language), under: "exercises")
        let next = tally.next.flatMap { try? Course.exerciseTitle($0, from: resources, language: language) }
        return CourseSummary(tally, unit: unit, next: next)
    }
}

@MainActor
final class CodeHost: CourseHost {
    let course: CourseID
    let app: CourseModel

    init(spec: CourseSpec, language: AppLanguage, route: String?, launch: LaunchOptions, study: CourseStudy) throws {
        course = spec.id
        app = try CourseModel(spec: spec, language: language, route: route, launch: launch, study: study)
    }

    func makeRoot() -> AnyView { AnyView(CodeRoot(app: app)) }
    func setLanguage(_ language: AppLanguage) { app.setLanguage(language) }
    func saveProgress() { app.progress.flush() }
    func requestReset() { app.confirmingReset = true }

    func reveal(item: String) {
        guard app.course.exercises.contains(where: { $0.id == item }) else { return }
        app.route = .exercise(item)
    }

    func review(item: String, run: ReviewRun) { app.review(item, run: run) }

    var location: String? { app.route.key }

    func open(route: String, anchor: String?) {
        switch Route(key: route) {
        case .chapter(let id) where app.course.chapter(id: id) != nil:
            app.route = .chapter(id)
            app.readingJump = anchor
        case .exercise(let id) where app.course.exercise(id: id) != nil:
            app.route = .exercise(id)
        case .overview, .playground:
            app.route = Route(key: route)!
        default:
            break
        }
    }

    func helpItems() -> [HelpItem] {
        [
            HelpItem(app.t("Course Overview", "Visão geral do curso")) { [app] in app.route = .overview },
            HelpItem(app.t("First Chapter: ", "Primeiro capítulo: ") + (app.course.chapters.first?.title ?? "")) { [app] in
                if let first = app.course.chapters.first { app.route = .chapter(first.id) }
            },
            HelpItem(app.t("Playground", "Rascunho")) { [app] in app.route = .playground },
        ] + app.spec.helpLinks.enumerated().map { i, link in
            HelpItem(link.title(app.language), url: link.url, startsGroup: i == 0)
        }
    }
}

/// O curso com o que as telas dele leem do ambiente.
private struct CodeRoot: View {
    let app: CourseModel

    var body: some View {
        ContentView()
            .environment(app)
            .environment(\.codeLanguage, app.engine)
    }
}

struct ContentView: View {
    @Environment(CourseModel.self) private var app
    @AppStorage(SettingsKey.showInspector) private var showInspector = true
    @State private var detailWidth: CGFloat = 800

    var body: some View {
        NavigationSplitView {
            Sidebar()
        } detail: {
            detail
                .frame(minWidth: 460, maxWidth: .infinity, maxHeight: .infinity)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { detailWidth = $0 }
        }
        // Aplicado ao split view, e não ao detalhe, o painel vira uma coluna de altura total em
        // Liquid Glass nativo, sem material legado por trás.
        .inspector(isPresented: $showInspector) {
            inspector
                .inspectorColumnWidth(min: Theme.inspectorMin, ideal: Theme.inspectorIdeal, max: Theme.inspectorMax)
                .toolbar {
                    ToolbarSpacer(.flexible)
                    ToolbarItem(placement: .primaryAction) { inspectorToggle }
                }
        }
        .responsiveInspector(isPresented: $showInspector)
        .focusedSceneValue(\.hasInspector, true)
        .toolbar {
            navigationButtons
            ToolbarItem(placement: .navigation) { breadcrumb }
                .sharedBackgroundVisibility(.hidden)
        }
        // Sem `.toolbarBackgroundVisibility(.hidden)`: ele também desliga o efeito de borda da
        // rolagem, e o texto passava por baixo do caminho na barra.
        .confirmationDialog(app.t("Reset progress?", "Zerar o progresso?"), isPresented: Bindable(app).confirmingReset) {
            Button(app.t("Reset", "Zerar"), role: .destructive) { app.resetProgress() }
        } message: {
            Text(app.t(
                "Deletes \(app.spec.resetWhat(.en)) you wrote in the exercises, the passed tests, the hints you saw, the chapters you read and the Playground, in English. Your Portuguese progress stays. This cannot be undone.",
                "Apaga \(app.spec.resetWhat(.pt)) que você escreveu nos exercícios, os testes passados, as dicas vistas, os capítulos lidos e o Rascunho, em português. O progresso em inglês fica. Não dá para desfazer."))
        }
    }

    @ViewBuilder private var detail: some View {
        switch app.route {
        case .overview: OverviewView()
        case .playground: app.playground.screen
        case .chapter:
            if let chapter = app.currentChapter { ChapterView(chapter: chapter).id(chapter.id + app.language.rawValue) }
        case .exercise:
            if let exercise = app.currentExercise {
                ExerciseView(session: app.session(exercise), showInspector: $showInspector).id(exercise.id + app.language.rawValue)
            }
        }
    }

    @ViewBuilder private var inspector: some View {
        switch app.route {
        case .overview: OverviewInspector()
        case .playground: app.playground.inspector
        case .chapter:
            if let chapter = app.currentChapter { ChapterInspector(chapter: chapter).id(chapter.id + app.language.rawValue) }
        case .exercise:
            if let exercise = app.currentExercise {
                ExerciseInspector(session: app.session(exercise)).id(exercise.id + app.language.rawValue)
            }
        }
    }

    @ToolbarContentBuilder
    private var navigationButtons: some ToolbarContent {
        if case .chapter = app.route {
            ToolbarItemGroup(placement: .navigation) {
                Button { app.goBack() } label: {
                    Label(app.t("Back", "Voltar"), systemImage: "chevron.left")
                }
                .disabled(!app.canGoBack)
                .help(app.t("Back", "Voltar"))
                Button { app.goForward() } label: {
                    Label(app.t("Forward", "Avançar"), systemImage: "chevron.right")
                }
                .disabled(!app.canGoForward)
                .help(app.t("Forward", "Avançar"))
            }
        } else if case .exercise = app.route, let exercise = app.currentExercise {
            let prev = app.course.previous(before: exercise)
            let next = app.course.next(after: exercise)
            ToolbarItemGroup(placement: .navigation) {
                Button { if let prev { app.route = .exercise(prev.id) } } label: {
                    Label(app.t("Previous Exercise", "Exercício anterior"), systemImage: "chevron.left")
                }
                .disabled(prev == nil)
                .help(prev.map { app.t("Previous exercise: ", "Exercício anterior: ") + "\($0.title) (⌘[)" }
                      ?? app.t("This is the first exercise", "Este é o primeiro exercício"))
                Button { if let next { app.route = .exercise(next.id) } } label: {
                    Label(app.t("Next Exercise", "Próximo exercício"), systemImage: "chevron.right")
                }
                .disabled(next == nil)
                .help(next.map { app.t("Next exercise: ", "Próximo exercício: ") + "\($0.title) (⌘])" }
                      ?? app.t("This is the last exercise", "Este é o último exercício"))
            }
        }
    }

    private var breadcrumb: some View {
        let compactExercise: Bool = if case .exercise = app.route { detailWidth < 740 } else { false }
        let (section, title, counter): (String, String, String?) = switch app.route {
        case .overview:
            (app.spec.name, app.t("Overview", "Visão geral"), nil)
        case .playground:
            (app.t("Lab", "Laboratório"), app.t("Playground", "Rascunho"), nil)
        case .chapter:
            (app.currentChapter.map(app.shortName) ?? "",
             app.currentChapter?.title ?? "",
             app.currentChapter.map(app.chapterPosition))
        case .exercise:
            (app.currentChapter.map(app.shortName) ?? app.t("Exercises", "Exercícios"),
             app.currentExercise?.title ?? "",
             nil)
        }
        return HStack(spacing: 6) {
            if compactExercise {
                // O título completo já aparece em destaque logo abaixo no cabeçalho do exercício;
                // em janelas menores, mostrar só o capítulo evita reticências e libera espaço para Testar.
                Text(section).fontWeight(.medium).foregroundStyle(Theme.secondary).fixedSize()
            } else {
                Text(section).foregroundStyle(Theme.secondary).fixedSize()
                Image(systemName: "chevron.compact.right").foregroundStyle(Theme.tertiary).accessibilityHidden(true)
                Text(title).fontWeight(.semibold).truncationMode(.tail)
                if let counter {
                    Text(counter)
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondary)
                        .monospacedDigit()
                        .fixedSize()
                        .padding(.leading, 4)
                }
            }
        }
        .font(.body)
        .lineLimit(1)
        .padding(.horizontal, 6)
        .modifier(WidthCap(limit: breadcrumbLimit))
        .id(breadcrumbLimit)
    }

    /// O teto do caminho varia conforme a rota e a largura útil, em degraus de 20 pt: na leitura
    /// quase não há botões à direita, então o título corre livre sem cortes.
    private var breadcrumbLimit: CGFloat {
        let raw: CGFloat = switch app.route {
        case .overview: min(460, max(180, detailWidth - 160))
        case .chapter: min(560, max(220, detailWidth - 220))
        case .playground: min(340, max(160, detailWidth - 320))
        case .exercise: detailWidth < 740 ? 180 : min(420, max(180, detailWidth - 440))
        }
        return (raw / 20).rounded(.down) * 20
    }

    private var inspectorToggle: some View {
        Button { showInspector.toggle() } label: {
            Label(showInspector ? app.t("Hide Inspector", "Esconder o painel") : app.t("Show Inspector", "Mostrar o painel"),
                  systemImage: "sidebar.right")
        }
        .labelStyle(.iconOnly)
        .tint(showInspector ? Theme.accent : Color?.none)
        .help(showInspector ? app.t("Hide Inspector (⌥⌘0)", "Esconder o painel (⌥⌘0)") : app.t("Show Inspector (⌥⌘0)", "Mostrar o painel (⌥⌘0)"))
    }
}

struct Sidebar: View {
    @Environment(CourseModel.self) private var app

    var body: some View {
        // O rodapé fica abaixo da lista, e não num safeAreaInset: numa janela baixa a última
        // linha da lista aparecia por baixo dele.
        VStack(spacing: 0) {
            list
                .safeAreaBar(edge: .top, spacing: 4) { ToolchainHeader() }
                .scrollEdgeEffectStyle(.hard, for: .top)
            Divider().padding(.horizontal, 12)
            progress
        }
        // Na raiz da coluna: aplicada só à lista, de dentro da pilha, a largura era ignorada e
        // numa primeira abertura a barra lateral saía estreita, com os nomes cortados.
        .navigationSplitViewColumnWidth(min: Theme.sidebarMin, ideal: Theme.sidebarIdeal, max: Theme.sidebarMax)
    }

    /// Quantos exercícios já passaram em todos os testes.
    private var progress: some View {
        let total = app.course.exercises.count
        let solved = app.solvedCount
        return SidebarProgress(
            value: Double(solved), total: Double(max(total, 1)),
            summary: app.t("\(solved) of \(total) exercises", "\(solved) de \(total) exercícios")
        )
    }

    private var list: some View {
        ScrollViewReader { proxy in
            rows
                .sidebarAutoScroll(proxy: proxy, route: app.route)
        }
    }

    private var rows: some View {
        List(selection: Binding(get: { app.route }, set: { if let r = $0 { app.route = r } })) {
            NavigationLink(value: Route.overview) {
                SidebarLabel(title: app.t("Overview", "Visão geral"), symbol: "house")
            }
            .id(Route.overview)
            NavigationLink(value: Route.playground) {
                SidebarLabel(title: app.t("Playground", "Rascunho"), symbol: "square.and.pencil")
            }
            .id(Route.playground)
            ForEach(app.course.chapters) { chapter in
                Section {
                    NavigationLink(value: Route.chapter(chapter.id)) {
                        Label {
                            HStack(spacing: 6) {
                                Text(chapter.part == .course ? app.t("Reading", "Leitura") : app.t("The guide", "O guia")).lineLimit(1)
                                Spacer(minLength: 4)
                                if app.progress.isRead(chapter.id) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .rowTint(Theme.pass)
                                        .accessibilityLabel(app.t("read", "lido"))
                                }
                            }
                        } icon: {
                            Image(systemName: chapter.part == .course ? "book" : "text.magnifyingglass").whiteWhenSelected()
                        }
                        .whiteWhenSelected()
                    }
                    .id(Route.chapter(chapter.id))
                    ForEach(chapter.exercises) { exercise in
                        NavigationLink(value: Route.exercise(exercise.id)) {
                            ExerciseRow(exercise: exercise, progress: app.progress.progress(exercise.id))
                        }
                        .id(Route.exercise(exercise.id))
                    }
                } header: {
                    Text(chapter.part == .course ? "\(chapter.number). \(chapter.title)" : app.t("Guide \(chapter.number) · ", "Guia \(chapter.number) · ") + chapter.title)
                        .foregroundStyle(Theme.secondary)
                }
            }
        }
        .listStyle(.sidebar)
    }
}

private struct ExerciseRow: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.codeLanguage) private var language
    let exercise: Exercise
    let progress: ExerciseProgress

    var body: some View {
        Label {
            HStack(spacing: 6) {
                Text(exercise.title).lineLimit(1)
                Spacer(minLength: 4)
                if progress.solved {
                    Image(systemName: "checkmark.circle.fill")
                        .rowTint(Theme.pass)
                        .accessibilityLabel(lang.t("solved", "resolvido"))
                } else if progress.total > 0 {
                    Text("\(progress.passed)/\(progress.total)")
                        .font(.subheadline.monospacedDigit())
                        .rowTint(Theme.secondary)
                }
            }
        } icon: {
            Image(systemName: exercise.kind.symbol)
                .rowTint(progress.solved ? Theme.pass : Theme.secondary)
        }
        .whiteWhenSelected()
        .help("\(language?.kindLabel(exercise.kind, in: lang) ?? ""): \(exercise.concept)")
    }
}

/// O curso e a ferramenta em uso, no topo da barra lateral.
private struct ToolchainHeader: View {
    @Environment(CourseModel.self) private var app

    var body: some View {
        CourseSwitcher(app.spec.id, subtitle: subtitle, warns: app.toolchainState.isMissing)
            .help(app.toolchainState.toolchain?.version ?? subtitle)
    }

    private var subtitle: String {
        switch app.toolchainState {
        case .searching: app.spec.searching(app.language)
        case .found(let toolchain): toolchain.summary(in: app.language)
        case .missing(let outdated): outdated.map { app.t("\($0.title): too old", "\($0.title): velho demais") } ?? app.spec.notFound(app.language)
        }
    }
}

/// Mede o conteúdo pela largura natural, até `limit`. Um `.frame(width:)` fixo também limita, mas
/// a barra de ferramentas desloca um item fixo mais largo que o conteúdo quando ele está sozinho
/// no detalhe: o caminho ia para baixo do botão da barra lateral.
private struct WidthCap: ViewModifier {
    let limit: CGFloat

    func body(content: Content) -> some View {
        CappedLayout(limit: limit) { content }
    }
}

private struct CappedLayout: Layout {
    let limit: CGFloat

    private func width(_ subviews: Subviews) -> CGFloat {
        min(subviews.first?.sizeThatFits(.unspecified).width ?? 0, limit)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = width(subviews)
        let h = subviews.first?.sizeThatFits(ProposedViewSize(width: w, height: proposal.height)).height ?? 0
        return CGSize(width: w, height: h)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading,
                              proposal: ProposedViewSize(width: width(subviews), height: bounds.height))
    }
}
