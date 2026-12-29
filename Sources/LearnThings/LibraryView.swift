import LearnCore
import LearnUI
import SwiftUI

/// As Boas-vindas do app: todos os cursos, com o progresso de cada um e por onde continuar.
struct LibraryView: View {
    @Environment(Library.self) private var library

    var body: some View {
        NavigationSplitView {
            LibrarySidebar()
        } detail: {
            detail
                .scrollEdgeEffectStyle(.hard, for: .top)
                .frame(minWidth: 460, maxWidth: .infinity, maxHeight: .infinity)
                .measuresPane()
        }
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Text(library.page.title(library.language))
                    .font(.body.weight(.semibold))
                    .padding(.horizontal, 6)
            }
            .sharedBackgroundVisibility(.hidden)
        }
        .focusedSceneValue(\.hasInspector, false)
        .onAppear { library.refreshSummaries() }
    }

    @ViewBuilder private var detail: some View {
        switch library.page {
        case .courses: CoursesPage()
        case .review: ReviewPage()
        case .weakSpots: WeakSpotsPage()
        case .history: HistoryPage()
        case .notes: NotesPage()
        }
    }
}

extension Library.Page {
    func title(_ language: AppLanguage) -> String {
        switch self {
        case .courses: language.t("All Courses", "Todos os cursos")
        case .review: language.t("Review", "Revisão")
        case .weakSpots: language.t("Weak Spots", "Pontos fracos")
        case .history: language.t("History", "Histórico")
        case .notes: language.t("Bookmarks and Notes", "Marcadores e notas")
        }
    }
}

/// Todos os cursos: a abertura, o que há para hoje e um cartão por curso.
private struct CoursesPage: View {
    @Environment(Library.self) private var library
    @Environment(\.textScale) private var scale
    @Environment(\.colorScheme) private var scheme
    @Environment(\.pane) private var pane

    var body: some View {
        let weak = library.weakSpots
        let due = library.reviewQueue.count
        let streak = library.history.currentStreak > 0
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                heroHeader
                VStack(alignment: .leading, spacing: 20) {
                    if streak { StreakLine() }
                    if due > 0 { ReviewTodaySection(count: due) }
                    if !weak.isEmpty { WeakSpotsSection(spots: weak) }
                }
                .padding(.horizontal, 28)
                .padding(.top, due > 0 || !weak.isEmpty || streak ? 12 : 0)
                .frame(maxWidth: Theme.overviewGridMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .top), count: cardColumns), spacing: 16) {
                    ForEach(Courses.ids) { course in
                        CourseCard(course: course, summary: library.summaries[course])
                    }
                }
                .padding(.horizontal, 28)
                .padding(.top, 20)
                .padding(.bottom, 32)
                .frame(maxWidth: Theme.overviewGridMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
        }
        .heroUnderToolbar()
    }

    /// Até quatro por linha, e nunca uma linha com um cartão sozinho.
    private var cardColumns: Int {
        var columns = min(max(Int((pane.pageWidth + 16) / (270 * min(scale, 1.3) + 16)), 1), 4)
        while columns > 2 && Courses.ids.count % columns == 1 { columns -= 1 }
        return columns
    }

    /// Faixa de abertura com degradê sutil das cores dos cursos e `backgroundExtensionEffect()`,
    /// dando profundidade sob o Liquid Glass da barra lateral tanto no claro quanto no escuro.
    private var heroHeader: some View {
        let washOpacity = scheme == .dark ? 0.16 : 0.11
        return ZStack(alignment: .bottomLeading) {
            LinearGradient(
                stops: [
                    .init(color: CourseID.sql.color.opacity(washOpacity), location: 0),
                    .init(color: CourseID.tcp.color.opacity(washOpacity * 0.75), location: 0.45),
                    .init(color: CourseID.rust.color.opacity(washOpacity * 0.55), location: 0.8),
                    .init(color: .clear, location: 1),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .backgroundExtensionEffect()

            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .center, spacing: 12) {
                    Text("Learn Things")
                        .font(Theme.display(min(scale, 1.45)))
                        .tracking(-0.5)
                        .foregroundStyle(Theme.text)
                    Spacer(minLength: 12)
                    Menu {
                        Picker(library.t("Language", "Idioma"), selection: Binding(get: { library.language }, set: { library.setLanguage($0) })) {
                            ForEach(AppLanguage.allCases) { language in
                                Text(language.displayName).tag(language)
                            }
                        }
                        .pickerStyle(.inline)
                    } label: {
                        Label(library.language.displayName, systemImage: "globe")
                    }
                    .menuStyle(.button)
                    .fixedSize()
                    .help(library.t("Language of the courses and the app", "Idioma dos cursos e do app"))
                }
                Text(library.t("Every course has its own lab: read, run, get graded by tests.",
                               "Cada curso tem o seu laboratório: leia, rode, seja corrigido por testes."))
                    .font(Theme.scaled(16, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 28)
            .padding(.top, 74)
            .padding(.bottom, 22)
            .frame(maxWidth: Theme.overviewGridMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }
}

private enum LibrarySidebarSelection: Hashable {
    case page(Library.Page)
    case course(CourseID)
}

private struct LibrarySidebar: View {
    @Environment(Library.self) private var library

    private var selection: Binding<LibrarySidebarSelection?> {
        Binding(
            get: { .page(library.page) },
            set: { next in
                switch next {
                case .course(let course): library.open(course)
                case .page(let page): library.show(page)
                case nil: break
                }
            }
        )
    }

    var body: some View {
        List(selection: selection) {
            Label {
                Text(library.t("All Courses", "Todos os cursos"))
                    .fontWeight(.semibold)
            } icon: {
                Image(systemName: "square.grid.2x2").whiteWhenSelected()
            }
            .whiteWhenSelected()
            .tag(LibrarySidebarSelection.page(.courses))

            let due = library.reviewQueue.count
            if due > 0 || library.page == .review {
                PageRow(title: library.t("Review", "Revisão"), symbol: "clock.arrow.trianglehead.counterclockwise.rotate.90", count: due)
                    .tag(LibrarySidebarSelection.page(.review))
            }
            let weak = library.weakSpots.count
            if weak > 0 || library.page == .weakSpots {
                PageRow(title: library.t("Weak Spots", "Pontos fracos"), symbol: "exclamationmark.triangle", count: weak)
                    .tag(LibrarySidebarSelection.page(.weakSpots))
            }
            let streak = library.history.currentStreak
            PageRow(title: library.t("History", "Histórico"), symbol: "calendar", count: streak, unit: .init(
                symbol: "flame.fill",
                text: library.t(streak == 1 ? "1 day in a row" : "\(streak) days in a row", streak == 1 ? "1 dia seguido" : "\(streak) dias seguidos")))
                .tag(LibrarySidebarSelection.page(.history))
            let noted = library.notes.itemCount
            if noted > 0 || library.page == .notes {
                PageRow(title: library.t("Bookmarks and Notes", "Marcadores e notas"), symbol: "bookmark", count: noted)
                    .tag(LibrarySidebarSelection.page(.notes))
            }

            SidebarGroup(library.t("Courses", "Cursos")) {
                ForEach(Courses.ids) { course in
                    HStack(spacing: 8) {
                        CourseBadge(course, size: 20)
                        Text(course.title(library.language))
                            .lineLimit(1)
                            .whiteWhenSelected()
                        Spacer(minLength: 4)
                        if let summary = library.summaries[course], summary.total > 0 {
                            Text("\(summary.done)/\(summary.total)")
                                .font(.subheadline.monospacedDigit())
                                .rowTint(Theme.secondary)
                        }
                    }
                    .tag(LibrarySidebarSelection.course(course))
                }
            }
        }
        .listStyle(.sidebar)
        .safeAreaBar(edge: .top, spacing: 4) {
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Image(systemName: "books.vertical.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 28, height: 28)
                        .background(Color.accentColor.gradient, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Learn Things")
                            .font(.body.weight(.semibold))
                        Text(library.t("\(Courses.ids.count) courses", "\(Courses.ids.count) cursos"))
                            .font(.subheadline)
                            .foregroundStyle(Theme.secondary)
                    }
                    .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 6)
                Divider().padding(.horizontal, 12)
            }
        }
        .scrollEdgeEffectStyle(.hard, for: .top)
        .navigationSplitViewColumnWidth(min: Theme.sidebarMin, ideal: Theme.sidebarIdeal, max: Theme.sidebarMax)
    }
}

/// Uma página do app na barra lateral, com quantos itens ela tem. Onde o número não conta itens,
/// `unit` diz o que ele é, com um símbolo e por extenso.
private struct PageRow: View {
    struct Unit {
        let symbol: String
        let text: String
    }

    let title: String
    let symbol: String
    let count: Int
    var unit: Unit?

    var body: some View {
        Label {
            HStack(spacing: 6) {
                Text(title).lineLimit(1)
                Spacer(minLength: 4)
                if count > 0 {
                    HStack(spacing: 3) {
                        if let unit { Image(systemName: unit.symbol).imageScale(.small) }
                        Text("\(count)")
                    }
                    .font(.subheadline.monospacedDigit())
                    .rowTint(Theme.secondary)
                    .help(unit?.text ?? "")
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(unit?.text ?? "\(count)")
                }
            }
        } icon: {
            Image(systemName: symbol).whiteWhenSelected()
        }
        .whiteWhenSelected()
    }
}

/// Um curso nas Boas-vindas: o que ele ensina, quanto já foi feito e o próximo passo.
private struct CourseCard: View {
    @Environment(Library.self) private var library
    @Environment(\.textScale) private var scale
    @State private var hovered = false
    let course: CourseID
    let summary: CourseSummary?

    var body: some View {
        let lang = library.language
        let shape = RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
        Button { library.open(course) } label: {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 12) {
                    CourseBadge(course, size: 40)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(course.title(lang))
                            .font(Theme.scaled(17, scale: scale, maxFactor: 1.4, weight: .semibold))
                            .foregroundStyle(Theme.text)
                        Text(course.tagline(lang))
                            .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
                            .foregroundStyle(Theme.secondary)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                Spacer(minLength: 0)
                if let summary {
                    VStack(alignment: .leading, spacing: 8) {
                        ZeroSafeProgressBar(value: Double(summary.done), total: Double(max(summary.total, 1)), tint: course.color)
                            .accessibilityLabel(lang.t("Progress", "Progresso"))
                        HStack(alignment: .firstTextBaseline) {
                            count(summary.done, of: summary.total, summary.unit)
                            Spacer(minLength: 8)
                            Text(action(summary))
                                .fontWeight(.semibold)
                                .foregroundStyle(course.accessibleColor)
                        }
                        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.35))
                        if let secondary = summary.secondary {
                            count(secondary.done, of: secondary.total, secondary.unit)
                                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.35))
                        }
                        if let next = summary.next {
                            Text(lang.t("Next to solve: ", "Próximo a resolver: ") + next)
                                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.35))
                                .foregroundStyle(Theme.secondary)
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                    }
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, minHeight: 164, alignment: .topLeading)
            .background(hovered ? Theme.selection : Theme.fill, in: shape)
            .overlay(shape.strokeBorder(hovered ? course.color.opacity(0.45) : Theme.hairline, lineWidth: hovered ? 1.25 : 1))
            .contentShape(shape)
            .motionSafeAnimation(.easeOut(duration: 0.14), value: hovered)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .help(hint)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(hint)
    }

    private func count(_ done: Int, of total: Int, _ unit: String) -> some View {
        Text(library.t("\(done) of \(total) ", "\(done) de \(total) ") + unit)
            .monospacedDigit()
            .foregroundStyle(Theme.secondary)
    }

    private func action(_ summary: CourseSummary) -> String {
        let lang = library.language
        if summary.finished { return lang.t("Review", "Revisar") }
        return summary.started ? lang.t("Continue", "Continuar") : lang.t("Start", "Começar")
    }

    /// Abrir um curso volta à última tela aberta nele, que pode não ser o próximo a resolver.
    private var hint: String {
        summary?.started == true
            ? library.t("Reopens the last screen you had open in this course", "Reabre a última tela que você abriu neste curso")
            : library.t("Opens the first screen of the course", "Abre a primeira tela do curso")
    }
}
