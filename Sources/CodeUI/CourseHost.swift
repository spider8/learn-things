import LearnCore
import LearnUI
import SwiftUI
import CodeCore

/// Um curso de programação dentro do Learn Things: as telas comuns com o que o curso declara.
package enum CodeCourse {
    package static func entry(_ id: CourseID, spec: @escaping @MainActor @Sendable () -> CourseSpec) -> CourseEntry {
        CourseEntry(id: id, open: { CodeHost(spec: spec(), language: $0, route: $1) }, summary: { summary(spec(), $0) })
    }

    @MainActor static func summary(_ spec: CourseSpec, _ language: AppLanguage) -> CourseSummary {
        let unit = language.t("exercises", "exercícios")
        guard let course = try? spec.language.loadCourse(language) else {
            return CourseSummary(done: 0, total: 0, unit: unit)
        }
        let progress = ProgressStore(url: ProgressStore.defaultURL(for: spec.id, language: language))
        let solved = course.exercises.filter { progress.progress($0.id).solved }
        let next = course.exercises.first { !progress.progress($0.id).solved }
        return CourseSummary(done: solved.count, total: course.exercises.count, unit: unit, next: next?.title)
    }
}

@MainActor
final class CodeHost: CourseHost {
    let course: CourseID
    let app: AppModel

    init(spec: CourseSpec, language: AppLanguage, route: String?) {
        course = spec.id
        app = AppModel(spec: spec, language: language, route: route)
    }

    func makeRoot() -> AnyView { AnyView(CodeRoot(app: app)) }
    func setLanguage(_ language: AppLanguage) { app.setLanguage(language) }
    func prepareToQuit() async { app.progress.flush() }
    func requestReset() { app.confirmingReset = true }

    func helpItems() -> [HelpItem] {
        [
            HelpItem(app.t("Course Overview", "Visão geral do curso")) { [app] in app.route = .welcome },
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
    let app: AppModel
    @AppStorage("textScale") private var textScale = 1.0

    var body: some View {
        ContentView()
            .environment(app)
            .environment(\.textScale, textScale)
            .environment(\.appLanguage, app.language)
            .environment(\.locale, app.language.locale)
            .environment(\.codeLanguage, app.engine)
    }
}

struct ContentView: View {
    @Environment(AppModel.self) private var app
    @AppStorage("showInspector") private var showInspector = true
    @State private var detailWidth: CGFloat = 800

    var body: some View {
        NavigationSplitView {
            Sidebar()
        } detail: {
            detail
                .frame(minWidth: 560, maxWidth: .infinity, maxHeight: .infinity)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { detailWidth = $0 }
        }
        // Aplicado ao split view, e não ao detalhe, o painel vira uma coluna de altura total em
        // vidro, com a sua parte da barra de ferramentas por cima.
        .inspector(isPresented: $showInspector) {
            inspector
                .inspectorColumnWidth(min: 280, ideal: 330, max: 440)
                .background { BehindWindowMaterial().ignoresSafeArea() }
                .toolbar {
                    ToolbarSpacer(.flexible)
                    ToolbarItem(placement: .primaryAction) { inspectorToggle }
                }
        }
        .toolbar {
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
        case .welcome: WelcomeView()
        case .playground: app.playground.screen
        case .chapter:
            if let chapter = app.currentChapter { ChapterView(chapter: chapter).id(chapter.id + app.language.rawValue) }
        case .exercise:
            if let exercise = app.currentExercise {
                ExerciseView(session: app.session(exercise)).id(exercise.id + app.language.rawValue)
            }
        }
    }

    @ViewBuilder private var inspector: some View {
        switch app.route {
        case .welcome: WelcomeInspector()
        case .playground: app.playground.inspector
        case .chapter:
            if let chapter = app.currentChapter { ChapterInspector(chapter: chapter).id(chapter.id + app.language.rawValue) }
        case .exercise:
            if let exercise = app.currentExercise {
                ExerciseInspector(session: app.session(exercise)).id(exercise.id + app.language.rawValue)
            }
        }
    }

    private var breadcrumb: some View {
        let (section, title): (String, String) = switch app.route {
        case .welcome: (app.spec.name, app.t("Overview", "Visão geral"))
        case .playground: (app.t("Lab", "Laboratório"), app.t("Playground", "Rascunho"))
        case .chapter: (app.currentChapter.map(app.shortName) ?? "", app.currentChapter?.title ?? "")
        // Só o número: com o nome do capítulo, numa janela estreita o caminho empurrava o
        // Testar para o menu de sobra da barra.
        case .exercise: (app.currentChapter.map(app.shortName) ?? app.t("Exercises", "Exercícios"),
                         app.currentExercise?.title ?? "")
        }
        return HStack(spacing: 6) {
            Text(section).foregroundStyle(Theme.secondary).fixedSize()
            Image(systemName: "chevron.compact.right").foregroundStyle(Theme.tertiary)
            Text(title).fontWeight(.semibold).truncationMode(.tail)
        }
        .font(.body)
        .lineLimit(1)
        .padding(.horizontal, 6)
        // A barra mede o item pela largura natural e manda para o menu de sobra (») o que não
        // cabe. Numa janela estreita o caminho tinha mais de 200 pt e empurrava o Testar para
        // lá; com o teto do que sobra dos botões, quem cede é o título, com reticências.
        .modifier(WidthCap(limit: breadcrumbLimit))
        .id(breadcrumbLimit)
    }

    /// O teto do caminho, em degraus de 20 pt: a barra só mede o item de novo quando ele vira
    /// outra view (`.id`), e não quando muda só o layout por dentro.
    private var breadcrumbLimit: CGFloat {
        (min(340, max(120, detailWidth - 380)) / 20).rounded(.down) * 20
    }

    private var inspectorToggle: some View {
        Button { showInspector.toggle() } label: {
            Label(showInspector ? app.t("Hide Inspector", "Esconder o painel") : app.t("Show Inspector", "Mostrar o painel"),
                  systemImage: "sidebar.right")
        }
        .labelStyle(.iconOnly)
        .help(showInspector ? app.t("Hide Inspector (⌥⌘0)", "Esconder o painel (⌥⌘0)") : app.t("Show Inspector (⌥⌘0)", "Mostrar o painel (⌥⌘0)"))
    }
}

struct Sidebar: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        // O rodapé fica abaixo da lista, e não num safeAreaInset: numa janela baixa a última
        // linha da lista aparecia por baixo dele.
        VStack(spacing: 0) {
            list
                .safeAreaBar(edge: .top, spacing: 4) { ToolchainHeader() }
                .scrollEdgeEffectStyle(.hard, for: .top)
            Divider().padding(.horizontal, 12)
            ProgressFooter()
        }
        // Na raiz da coluna: aplicada só à lista, de dentro da pilha, a largura era ignorada e
        // numa primeira abertura a barra lateral saía estreita, com os nomes cortados.
        .navigationSplitViewColumnWidth(min: 230, ideal: 270, max: 340)
    }

    private var list: some View {
        ScrollViewReader { proxy in
            rows
                // Aberto direto num capítulo adiantado (pela última tela salva ou por `-route`), o
                // item escolhido ficava fora da vista, abaixo da dobra. A lista ainda está se
                // montando no primeiro instante, por isso a espera.
                .task {
                    try? await Task.sleep(for: .milliseconds(300))
                    proxy.scrollTo(app.route, anchor: .center)
                }
        }
    }

    private var rows: some View {
        List(selection: Binding(get: { app.route }, set: { if let r = $0 { app.route = r } })) {
            NavigationLink(value: Route.welcome) {
                SidebarLabel(title: app.t("Overview", "Visão geral"), symbol: "house")
            }
            NavigationLink(value: Route.playground) {
                SidebarLabel(title: app.t("Playground", "Rascunho"), symbol: "square.and.pencil")
            }
            ForEach(app.course.chapters) { chapter in
                Section(chapter.part == .course ? "\(chapter.number). \(chapter.title)" : app.t("Guide \(chapter.number) · ", "Guia \(chapter.number) · ") + chapter.title) {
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

private struct SidebarLabel: View {
    let title: String
    let symbol: String

    var body: some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: symbol).whiteWhenSelected()
        }
        .whiteWhenSelected()
    }
}

/// Quantos exercícios já passaram em todos os testes.
private struct ProgressFooter: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let total = app.course.exercises.count
        let solved = app.solvedCount
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(app.t("Progress", "Progresso"))
                Spacer()
                Text(app.t("\(solved) of \(total) exercises", "\(solved) de \(total) exercícios")).monospacedDigit()
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Theme.secondary)
            ProgressView(value: Double(solved), total: Double(max(total, 1)))
                .accessibilityLabel(app.t("Progress", "Progresso"))
                .accessibilityValue(app.t("\(solved) of \(total) exercises", "\(solved) de \(total) exercícios"))
                .tint(Theme.pass)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
    }
}

/// O curso e a ferramenta em uso, no topo da barra lateral.
private struct ToolchainHeader: View {
    @Environment(AppModel.self) private var app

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
