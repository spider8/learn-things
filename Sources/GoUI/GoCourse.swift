import LearnCore
import LearnUI
import SwiftUI
import GoCore

/// O curso de Go dentro do Learn Things.
public enum GoCourse {
    public static let entry = CourseEntry(id: .go, open: { GoHost(language: $0, route: $1) }, summary: summary(_:))

    @MainActor static func summary(_ language: AppLanguage) -> CourseSummary {
        let unit = language.t("exercises", "exercícios")
        guard let course = try? Course.load(from: Course.resourceDirectory, language: language) else {
            return CourseSummary(done: 0, total: 0, unit: unit)
        }
        let progress = ProgressStore(url: ProgressStore.defaultURL(for: language))
        let solved = course.exercises.filter { progress.progress($0.id).solved }
        let next = course.exercises.first { !progress.progress($0.id).solved }
        return CourseSummary(done: solved.count, total: course.exercises.count, unit: unit, next: next?.title)
    }
}

@MainActor
final class GoHost: CourseHost {
    let course = CourseID.go
    let app: AppModel

    init(language: AppLanguage, route: String?) {
        app = AppModel(language: language, route: route)
    }

    func makeRoot() -> AnyView { AnyView(GoRoot(app: app)) }
    func setLanguage(_ language: AppLanguage) { app.setLanguage(language) }
    func requestReset() { app.confirmingReset = true }

    func helpItems() -> [HelpItem] {
        [
            HelpItem(app.t("Course Overview", "Visão geral do curso")) { [app] in app.route = .welcome },
            HelpItem(app.t("First Chapter: ", "Primeiro capítulo: ") + (app.course.chapters.first?.title ?? "")) { [app] in
                if let first = app.course.chapters.first { app.route = .chapter(first.id) }
            },
            HelpItem(app.t("Playground", "Rascunho")) { [app] in app.route = .playground },
            HelpItem(app.t("A Tour of Go", "Um Tour pelo Go"), url: "https://go.dev/tour/", startsGroup: true),
            HelpItem("Effective Go", url: "https://go.dev/doc/effective_go"),
            HelpItem(app.t("Language Specification", "Especificação da linguagem"), url: "https://go.dev/ref/spec"),
            HelpItem(app.t("Standard Library Documentation", "Documentação da biblioteca padrão"), url: "https://pkg.go.dev/std"),
        ]
    }
}

/// O curso com o que as telas dele leem do ambiente.
private struct GoRoot: View {
    let app: AppModel
    @AppStorage("textScale") private var textScale = 1.0

    var body: some View {
        ContentView()
            .environment(app)
            .environment(\.textScale, textScale)
            .environment(\.appLanguage, app.language)
            .environment(\.locale, app.language.locale)
    }
}

struct ContentView: View {
    @Environment(AppModel.self) private var app
    @AppStorage("showInspector") private var showInspector = true

    var body: some View {
        NavigationSplitView {
            Sidebar()
        } detail: {
            detail
                .frame(minWidth: 560, maxWidth: .infinity, maxHeight: .infinity)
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
                "Deletes the code you wrote in the exercises, the passed tests, the hints you saw, the chapters you read and the Playground, in English. Your Portuguese progress stays. This cannot be undone.",
                "Apaga o código que você escreveu nos exercícios, os testes passados, as dicas vistas, os capítulos lidos e o Rascunho, em português. O progresso em inglês fica. Não dá para desfazer."))
        }
    }

    @ViewBuilder private var detail: some View {
        switch app.route {
        case .welcome: WelcomeView()
        case .playground: PlaygroundView()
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
        case .playground: PlaygroundInspector()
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
        case .welcome: ("Go", app.t("Overview", "Visão geral"))
        case .playground: (app.t("Lab", "Laboratório"), app.t("Playground", "Rascunho"))
        case .chapter: (app.t("Chapter ", "Capítulo ") + "\(app.currentChapter?.number ?? 0)", app.currentChapter?.title ?? "")
        // Só o número: com o nome do capítulo, numa janela estreita o caminho empurrava o
        // Testar para o menu de sobra da barra.
        case .exercise: (app.currentChapter.map { app.t("Chapter ", "Capítulo ") + "\($0.number)" } ?? app.t("Exercises", "Exercícios"),
                         app.currentExercise?.title ?? "")
        }
        return HStack(spacing: 6) {
            Text(section).foregroundStyle(Theme.secondary)
            Image(systemName: "chevron.compact.right").foregroundStyle(Theme.tertiary)
            Text(title).fontWeight(.semibold)
        }
        .font(.body)
        .lineLimit(1)
        .padding(.horizontal, 6)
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
        List(selection: Binding(get: { app.route }, set: { if let r = $0 { app.route = r } })) {
            NavigationLink(value: Route.welcome) {
                SidebarLabel(title: app.t("Overview", "Visão geral"), symbol: "house")
            }
            NavigationLink(value: Route.playground) {
                SidebarLabel(title: app.t("Playground", "Rascunho"), symbol: "square.and.pencil")
            }
            ForEach(app.course.chapters) { chapter in
                Section("\(chapter.number). \(chapter.title)") {
                    NavigationLink(value: Route.chapter(chapter.id)) {
                        Label {
                            HStack(spacing: 6) {
                                Text(app.t("Reading", "Leitura")).lineLimit(1)
                                Spacer(minLength: 4)
                                if app.progress.isRead(chapter.id) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .rowTint(Theme.pass)
                                        .accessibilityLabel(app.t("read", "lido"))
                                }
                            }
                        } icon: {
                            Image(systemName: "book").whiteWhenSelected()
                        }
                        .whiteWhenSelected()
                    }
                    ForEach(chapter.exercises) { exercise in
                        NavigationLink(value: Route.exercise(exercise.id)) {
                            ExerciseRow(exercise: exercise, progress: app.progress.progress(exercise.id))
                        }
                    }
                }
            }
        }
        .listStyle(.sidebar)
    }
}

private struct ExerciseRow: View {
    @Environment(\.appLanguage) private var lang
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
        .help("\(exercise.kind.label(lang)): \(exercise.concept)")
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

/// Cor de um ícone ou selo numa linha da barra lateral. Na linha selecionada vira branco:
/// sobre o azul da seleção as cores do app somem, ainda mais com "Aumentar contraste".
private struct RowTint: ViewModifier {
    @Environment(\.backgroundProminence) private var prominence
    let color: Color

    func body(content: Content) -> some View {
        content.foregroundStyle(prominence == .increased ? AnyShapeStyle(.white) : AnyShapeStyle(color))
    }
}

/// Branco na linha selecionada, e a cor do sistema fora dela. O sistema já faz isso, menos no
/// escuro com "Aumentar contraste", em que deixa texto e ícone num azul-claro apagado sobre
/// o azul da seleção. O ícone de um `Label` não herda o estilo do rótulo: leva o seu.
private struct WhiteWhenSelected: ViewModifier {
    @Environment(\.backgroundProminence) private var prominence

    func body(content: Content) -> some View {
        if prominence == .increased {
            content.foregroundStyle(.white)
        } else {
            content
        }
    }
}

private extension View {
    func rowTint(_ color: Color) -> some View { modifier(RowTint(color: color)) }
    func whiteWhenSelected() -> some View { modifier(WhiteWhenSelected()) }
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

/// O curso e o compilador em uso, no topo da barra lateral.
private struct ToolchainHeader: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        CourseSwitcher(.go, subtitle: subtitle, warns: app.toolchainState.isMissing)
            .help(app.toolchainState.toolchain?.version ?? subtitle)
    }

    private var subtitle: String {
        switch app.toolchainState {
        case .searching: app.t("Looking for go…", "Procurando o go…")
        case .found(let toolchain): "Go \(toolchain.shortVersion)"
        case .missing(let outdated): outdated.map { app.t("Go \($0.shortVersion): too old", "Go \($0.shortVersion): velho demais") }
            ?? app.t("Go not found", "Go não encontrado")
        }
    }
}
