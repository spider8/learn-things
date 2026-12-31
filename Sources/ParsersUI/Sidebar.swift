import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

struct Sidebar: View {
    @Environment(Navigator.self) private var nav
    @Environment(CourseModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                List(selection: Binding(get: { nav.route }, set: { if let r = $0 { nav.go(r) } })) {
                    NavigationLink(value: Route.overview) {
                        SidebarLabel(title: app.t("Overview", "Visão geral"), symbol: "house")
                    }
                    .id(Route.overview)

                    ForEach(Catalog.readingSections(for: app.language)) { section in
                        SidebarSection(section: section)
                    }

                    SidebarGroup(app.t("Exercises", "Exercícios")) {
                        ForEach(app.book.modules.indices, id: \.self) { m in
                            DisclosureGroup(isExpanded: moduleBinding(m)) {
                                ForEach(app.book.exercises(inModule: m)) { ex in
                                    NavigationLink(value: Route.exercise(ex.id)) {
                                        ExerciseRow(exercise: ex, progress: app.progress.progress(ex.id))
                                    }
                                    .id(Route.exercise(ex.id))
                                }
                            } label: {
                                // DisclosureGroup only responds on the little arrow; the whole
                                // title also opens and closes it.
                                ModuleLabel(index: m, title: app.book.modules[m], exercises: app.book.exercises(inModule: m))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        if reduceMotion {
                                            moduleBinding(m).wrappedValue.toggle()
                                        } else {
                                            withAnimation { moduleBinding(m).wrappedValue.toggle() }
                                        }
                                    }
                                    .accessibilityAddTraits(.isButton)
                            }
                        }
                    }

                    ForEach(Catalog.toolSections(for: app.language)) { section in
                        SidebarSection(section: section)
                    }
                }
                .listStyle(.sidebar)
                .safeAreaBar(edge: .top, spacing: 4) {
                    VStack(spacing: 2) {
                        CourseSwitcher(.parsers)
                        GrammarHeader()
                    }
                }
                .scrollEdgeEffectStyle(.hard, for: .top)
                .sidebarAutoScroll(proxy: proxy, route: nav.route)
            }

            let solved = app.book.exercises.count { app.progress.progress($0.id).solved }
            Divider().padding(.horizontal, 12)
            SidebarProgress(
                value: Double(solved), total: Double(max(app.book.exercises.count, 1)),
                summary: app.language.exercises(solved, of: app.book.exercises.count)
            )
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
                        HStack {
                            Text(item.title)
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
    let index: Int
    let title: String
    let exercises: [Exercise]

    var body: some View {
        let solved = exercises.filter { app.progress.progress($0.id).solved }.count
        HStack {
            Text(title)
            Spacer()
            Text("\(solved)/\(exercises.count)")
                .font(.subheadline)
                .monospacedDigit()
                .foregroundStyle(solved == exercises.count ? Theme.pass : Theme.secondary)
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
                Image(systemName: "circle").rowTint(Catalog.exercisesColor).accessibilityHidden(true)
            }
        }
        .whiteWhenSelected()
        .exerciseState(solved: progress.solved, passed: progress.passed, total: progress.total, in: lang)
    }
}

/// The bench file at the top of the sidebar, like the project in the reference app.
private struct GrammarHeader: View {
    @Environment(CourseModel.self) private var app
    @Environment(Navigator.self) private var nav

    var body: some View {
        Button { nav.go(.grammar) } label: {
            HStack(spacing: 10) {
                // A file, not the course badge just above.
                Image(systemName: "doc.plaintext")
                    .font(.body)
                    .foregroundStyle(Catalog.build(for: app.language).color)
                    .frame(width: 28, height: 28)
                VStack(alignment: .leading, spacing: 1) {
                    Text(CalcGrammar.fileName).font(.body.weight(.semibold))
                    Text(app.grammarSummary).font(.caption).foregroundStyle(Theme.secondary)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Theme.tertiary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .contentShape(RoundedRectangle(cornerRadius: Theme.innerRadius))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 10)
        .help(app.t("Open the workbench grammar", "Abrir a gramática da bancada"))
    }
}
