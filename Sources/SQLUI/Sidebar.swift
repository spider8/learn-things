import SQLCore
import LearnCore
import LearnUI
import SwiftUI

struct Sidebar: View {
    @Environment(Navigator.self) private var nav
    @Environment(CourseModel.self) private var app

    var body: some View {
        let lang = app.language
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                List(selection: Binding(get: { nav.route }, set: { if let r = $0 { nav.go(r) } })) {
                    NavigationLink(value: Route.overview) {
                        SidebarLabel(title: lang.t("Overview", "Visão geral"), symbol: "house")
                    }
                    .id(Route.overview)

                    ForEach(app.catalog.parts) { section in
                        SidebarSection(section: section)
                    }

                    SidebarGroup(lang.t("Exercises", "Exercícios")) {
                        ForEach(app.book.modules.indices, id: \.self) { m in
                            DisclosureGroup(isExpanded: moduleBinding(m)) {
                                ForEach(app.book.exercises(inModule: m)) { ex in
                                    NavigationLink(value: Route.exercise(ex.id)) {
                                        ExerciseRow(exercise: ex, progress: app.progress.progress(ex.id))
                                    }
                                    .id(Route.exercise(ex.id))
                                }
                            } label: {
                                ModuleLabel(title: app.book.modules[m], exercises: app.book.exercises(inModule: m))
                            }
                        }
                    }

                    SidebarSection(section: app.catalog.tools)
                }
                .listStyle(.sidebar)
                .safeAreaBar(edge: .top, spacing: 4) {
                    VStack(spacing: 0) {
                        CourseSwitcher(.sql)
                        Divider().padding(.horizontal, 12)
                        DatabaseHeader()
                    }
                }
                .scrollEdgeEffectStyle(.hard, for: .top)
                .sidebarAutoScroll(proxy: proxy, route: nav.route)
            }

            Divider().padding(.horizontal, 12)
            progress
        }
    }

    /// Chapter exercises and practice ones are counted separately: the guide has some twenty times
    /// more, and in a single bar the practice ones vanished.
    private var progress: some View {
        let lang = app.language
        let guide = app.guideTally
        let practice = app.practiceTally
        return SidebarProgress {
            SidebarProgressLine(lang.t("Guide exercises", "Exercícios do guia"), value: Double(guide.done), total: Double(guide.total),
                                summary: lang.t("\(guide.done) of \(guide.total)", "\(guide.done) de \(guide.total)"))
                .help(lang.t("Exercises inside the chapters, solved or marked done", "Exercícios dentro dos capítulos, resolvidos ou marcados como feitos"))
            SidebarProgressLine(lang.t("Practice exercises", "Exercícios de prática"), value: Double(practice.done), total: Double(practice.total),
                                summary: lang.t("\(practice.done) of \(practice.total)", "\(practice.done) de \(practice.total)"))
        }
    }

    private func moduleBinding(_ m: Int) -> Binding<Bool> {
        Binding(get: { app.openModules.contains(m) }, set: { if $0 { app.openModules.insert(m) } else { app.openModules.remove(m) } })
    }
}

private struct SidebarSection: View {
    @Environment(CourseModel.self) private var app
    let section: NavSection

    var body: some View {
        SidebarGroup(section.title) {
            ForEach(section.items) { item in
                NavigationLink(value: item.route) {
                    Label {
                        HStack(alignment: .firstTextBaseline) {
                            Text(item.title)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 4)
                            SidebarBookmark(route: item.route.key)
                            if case .chapter(let id) = item.route, app.isRead(id) {
                                ReadMark()
                            }
                        }
                    } icon: {
                        Image(systemName: item.symbol).rowTint(section.color)
                    }
                    .whiteWhenSelected()
                }
                .id(item.route)
            }
        }
    }
}

private struct ModuleLabel: View {
    @Environment(CourseModel.self) private var app
    let title: String
    let exercises: [Exercise]

    var body: some View {
        let solved = exercises.filter { app.progress.progress($0.id).solved }.count
        HStack {
            Text(title).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            Spacer()
            Text("\(solved)/\(exercises.count)")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(solved == exercises.count ? Theme.pass : Theme.secondary)
                .accessibilityLabel(app.language.t("\(solved) of \(exercises.count) solved", "\(solved) de \(exercises.count) resolvidos"))
        }
    }
}

private struct ExerciseRow: View {
    @Environment(\.appLanguage) private var lang
    let exercise: Exercise
    let progress: ExerciseProgress

    var body: some View {
        Label {
            HStack(spacing: 4) {
                Text(exercise.title).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                SidebarBookmark(route: Route.exercise(exercise.id).key)
            }
        } icon: {
            if progress.solved {
                Image(systemName: "checkmark.circle.fill").rowTint(Theme.pass).accessibilityHidden(true)
            } else if progress.passed > 0 {
                Image(systemName: "circle.lefthalf.filled").rowTint(Theme.warn).accessibilityHidden(true)
            } else {
                Image(systemName: "circle").rowTint(Catalog.exercises).accessibilityHidden(true)
            }
        }
        .whiteWhenSelected()
        .exerciseState(solved: progress.solved, passed: progress.passed, total: progress.total, in: lang)
    }
}

/// The database behind it all, at the top of the sidebar like the open project in the reference
/// app: "loja", PostgreSQL's state and, on click, the actions on it.
private struct DatabaseHeader: View {
    @Environment(CourseModel.self) private var app
    @State private var open = false
    @State private var hovering = false

    var body: some View {
        let lang = app.language
        Button { open.toggle() } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    // The database, not the course badge just above.
                    Image(systemName: "cylinder.split.1x2.fill")
                        .font(.body)
                        .foregroundStyle(CourseID.sql.accessibleColor)
                        .frame(width: 28, height: 28)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(StoreDatabase.name)
                            .font(.callout.weight(.semibold).monospaced())
                            .foregroundStyle(Theme.text)
                        HStack(spacing: 5) {
                            Circle().fill(dotColor).frame(width: 6, height: 6)
                            Text(app.db.statusText)
                                .font(.subheadline)
                                .foregroundStyle(Theme.secondary)
                                .monospacedDigit()
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                    if app.db.busy > 0 {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.secondary)
                            .accessibilityHidden(true)
                    }
                }
                if case .starting(_, let fraction) = app.db.status {
                    ZeroSafeProgressBar(value: fraction, total: 1, tint: Theme.warn, height: 3)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(hovering || open ? Theme.hover : .clear, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .padding(.horizontal, 10)
        .padding(.bottom, 4)
        .help(lang.t("The store database, on the PostgreSQL 18 installed on this Mac", "Banco store, no PostgreSQL 18 instalado neste Mac"))
        .accessibilityLabel(lang.t("The store database, \(app.db.statusText)", "Banco store, \(app.db.statusText)"))
        .popover(isPresented: $open, arrowEdge: .trailing) {
            VStack(alignment: .leading, spacing: 12) {
                Text(app.db.statusText).font(.headline)
                Text(lang.t(
                    "Examples and the query editor run against the store database. Exercise grading uses a fresh copy of the template database for every check.",
                    "Exemplos e o editor rodam no banco store. As correções usam uma cópia nova do banco original a cada verificação."
                ))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Button(lang.t("Reset Database…", "Restaurar o banco…")) {
                        open = false
                        app.confirmingStoreReset = true
                    }
                    .disabled(!app.db.canReset)
                    Button(lang.t("Cancel Query", "Interromper consulta")) { app.db.cancelRunning() }
                        .disabled(app.db.busy == 0)
                    if case .failed = app.db.status {
                        Button(lang.t("Try Again", "Tentar de novo")) { Task { await app.db.start() } }
                    }
                }
                .controlSize(.small)
            }
            .padding(16)
            .frame(width: 320)
        }
    }

    private var dotColor: Color {
        switch app.db.status {
        case .ready: Theme.pass
        case .starting: Theme.warn
        case .failed: Theme.fail
        }
    }
}
