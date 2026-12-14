import LearnCore
import LearnUI
import SwiftUI

struct ContentView: View {
    @Environment(Navigator.self) private var nav
    @Environment(CourseModel.self) private var app
    @AppStorage(SettingsKey.showInspector) private var showInspector = true
    @State private var detailWidth: CGFloat = 800

    var body: some View {
        // A Visão geral ocupa a janela toda, como no app de referência: sem painel de leitura
        // e sem barra de navegação sobre a imagem. A preferência do painel não muda por isso.
        let overview = nav.route == .overview
        NavigationSplitView {
            Sidebar()
        } detail: {
            DetailView(route: nav.route)
                .frame(minWidth: 460, maxWidth: .infinity, maxHeight: .infinity)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { detailWidth = $0 }
        }
        // Aplicado ao split view, e não ao detalhe, o painel vira uma coluna de altura total, com a
        // sua parte da barra de ferramentas por cima, como no app de referência.
        // Na Visão geral o painel some sem que a preferência mude: o SwiftUI devolve `false` ao
        // binding nessa hora, e gravá-lo deixava o painel fechado em todas as outras telas. A
        // rota é lida na hora: quem recebe o `false` é o binding criado antes da troca de tela.
        .inspector(isPresented: Binding(get: { showInspector && !overview }, set: { if nav.route != .overview { showInspector = $0 } })) {
            InspectorView(route: nav.route)
                .inspectorColumnWidth(min: Theme.inspectorMin, ideal: Theme.inspectorIdeal, max: Theme.inspectorMax)
                .toolbar {
                    if !overview {
                        ToolbarSpacer(.flexible)
                        ToolbarItem(placement: .primaryAction) { inspectorToggle }
                    }
                }
        }
        .responsiveInspector(isPresented: $showInspector)
        .focusedSceneValue(\.hasInspector, !overview)
        .toolbarBackgroundVisibility(overview ? .hidden : .automatic, for: .windowToolbar)
        .toolbar {
            if !overview {
                ToolbarItemGroup(placement: .navigation) {
                    Button { nav.goBack() } label: { Label(app.t("Back", "Voltar"), systemImage: "chevron.left") }
                        .disabled(!nav.canGoBack)
                        .help(app.t("Back (⌘[)", "Voltar (⌘[)"))
                    Button { nav.goForward() } label: { Label(app.t("Forward", "Avançar"), systemImage: "chevron.right") }
                        .disabled(!nav.canGoForward)
                        .help(app.t("Forward (⌘])", "Avançar (⌘])"))
                }
                ToolbarItem(placement: .navigation) {
                    Breadcrumb(route: nav.route, detailWidth: detailWidth)
                }
                .sharedBackgroundVisibility(.hidden)
            }
        }
        .confirmationDialog(app.t("Reset progress?", "Zerar o progresso?"), isPresented: Bindable(app).confirmingReset) {
            Button(app.t("Reset", "Zerar"), role: .destructive) {
                nav.go(.overview)
                app.resetProgress()
            }
        } message: {
            Text(app.t(
                "Clears your progress in English: the code you wrote in exercises, passed tests, revealed hints, read chapters, recent screens, and your edited calc.gram. Progress in Portuguese stays. This cannot be undone.",
                "Apaga o progresso em português: o código que você escreveu nos exercícios, os testes passados, as dicas vistas, os capítulos lidos, as telas recentes e o calc.gram editado. O progresso em inglês fica. Não dá para desfazer."
            ))
        }
    }

    private var inspectorToggle: some View {
        Button { showInspector.toggle() } label: {
            Label(
                showInspector
                    ? app.t("Hide reading panel", "Esconder o painel de leitura")
                    : app.t("Show reading panel", "Mostrar o painel de leitura"),
                systemImage: "book.pages"
            )
                .symbolVariant(showInspector ? .fill : .none)
                .foregroundStyle(showInspector ? Color.accentColor : .primary)
        }
        .labelStyle(.iconOnly)
        .help(showInspector
            ? app.t("Hide reading panel (⌥⌘0)", "Esconder o painel de leitura (⌥⌘0)")
            : app.t("Show reading panel (⌥⌘0)", "Mostrar o painel de leitura (⌥⌘0)")
        )
    }
}

private struct Breadcrumb: View {
    @Environment(CourseModel.self) private var app
    let route: Route
    let detailWidth: CGFloat

    private var isExercise: Bool {
        if case .exercise = route { return true }
        return false
    }

    private var isBench: Bool { route == .bench }

    private var compact: Bool { isExercise && detailWidth < 720 }

    /// Teto em degraus de 20 pt para a barra reavaliar a largura e nunca expulsar "Testar" para ».
    private var limit: CGFloat {
        let reserved: CGFloat = isExercise ? 390 : isBench ? 310 : 180
        return (min(460, max(110, detailWidth - reserved)) / 20).rounded(.down) * 20
    }

    var body: some View {
        HStack(spacing: 5) {
            if !compact {
                ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                    Text(part).foregroundStyle(Theme.secondary).fixedSize()
                    Text("›").foregroundStyle(Theme.tertiary).accessibilityHidden(true)
                }
            }
            Text(title).fontWeight(.semibold).truncationMode(.tail)
            if !compact, let position {
                Text(position).foregroundStyle(Theme.secondary).monospacedDigit().fixedSize()
            }
        }
        .font(.body)
        .lineLimit(1)
        .padding(.horizontal, 6)
        .layoutPriority(-1)
        .modifier(BreadcrumbWidthCap(limit: limit))
        .id(limit)
    }

    /// "7 of 15": where the page sits in the chapter or exercise track.
    private var position: String? {
        switch route {
        case .chapter:
            let chapters = Catalog.chapters(for: app.language)
            return chapters.firstIndex { $0.route == route }.map {
                app.t("\($0 + 1) of \(chapters.count)", "\($0 + 1) de \(chapters.count)")
            }
        case .exercise(let id):
            let all = app.book.exercises
            return all.firstIndex { $0.id == id }.map {
                app.t("\($0 + 1) of \(all.count)", "\($0 + 1) de \(all.count)")
            }
        default:
            return nil
        }
    }

    private var parts: [String] { app.sectionParts(of: route) }
    private var title: String { app.title(of: route) }
}

private struct BreadcrumbWidthCap: ViewModifier {
    let limit: CGFloat

    func body(content: Content) -> some View {
        BreadcrumbCappedLayout(limit: limit) { content }
    }
}

private struct BreadcrumbCappedLayout: Layout {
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
        subviews.first?.place(
            at: CGPoint(x: bounds.minX, y: bounds.midY),
            anchor: .leading,
            proposal: ProposedViewSize(width: width(subviews), height: bounds.height)
        )
    }
}

struct DetailView: View {
    @Environment(CourseModel.self) private var app
    let route: Route

    var body: some View {
        switch route {
        case .exercise(let id):
            if let ex = app.book.exercise(id: id) {
                ExerciseView(session: app.session(for: ex)).id("\(id)-\(app.language.rawValue)")
            }
        case .chapter(let id):
            if let chapter = app.guide.chapter(id: id) {
                ChapterView(chapter: chapter).id("\(id)-\(app.language.rawValue)")
            }
        case .bench:
            BenchView()
        case .library:
            LibraryView()
        case .grammar:
            GrammarView()
        case .overview:
            OverviewView()
        }
    }
}

struct InspectorView: View {
    @Environment(CourseModel.self) private var app
    let route: Route

    var body: some View {
        switch route {
        case .exercise(let id):
            if let ex = app.book.exercise(id: id) { ExerciseInspector(session: app.session(for: ex)).id("\(id)-\(app.language.rawValue)") }
        case .chapter(let id):
            if let chapter = app.guide.chapter(id: id) { ChapterInspector(chapter: chapter).id("\(id)-\(app.language.rawValue)") }
        case .bench:
            BenchInspector()
        case .library:
            LibraryInspector()
        case .grammar:
            GrammarInspector()
        case .overview:
            // A Visão geral não abre o painel (veja o `.inspector` acima).
            EmptyView()
        }
    }
}
