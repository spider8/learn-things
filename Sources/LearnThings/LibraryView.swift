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
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    header
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 14, alignment: .top)], spacing: 14) {
                        ForEach(Courses.ids) { course in
                            CourseCard(course: course, summary: library.summaries[course])
                        }
                    }
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 22)
                .frame(maxWidth: 1040, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .frame(minWidth: 560, maxWidth: .infinity, maxHeight: .infinity)
        }
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Text(library.t("All Courses", "Todos os cursos"))
                    .font(.body.weight(.semibold))
                    .padding(.horizontal, 6)
            }
            .sharedBackgroundVisibility(.hidden)
        }
        .onAppear { library.refreshSummaries() }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Learn Things")
                    .font(.system(size: 34, weight: .bold, design: .serif))
                    .tracking(-0.4)
                Text(library.t("Six courses, each with its own lab: read, run, get graded by tests.",
                               "Seis cursos, cada um com o seu laboratório: leia, rode, seja corrigido por testes."))
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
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
    }
}

private struct LibrarySidebar: View {
    @Environment(Library.self) private var library

    var body: some View {
        List(selection: Binding<CourseID?>(get: { nil }, set: { if let course = $0 { library.open(course) } })) {
            Label(library.t("All Courses", "Todos os cursos"), systemImage: "square.grid.2x2")
                .listRowBackground(Color.primary.opacity(0.08).clipShape(.rect(cornerRadius: 8)))
            Section(library.t("Courses", "Cursos")) {
                ForEach(Courses.ids) { course in
                    NavigationLink(value: course) {
                        HStack(spacing: 8) {
                            CourseBadge(course, size: 20)
                            Text(course.title(library.language)).lineLimit(1)
                            Spacer(minLength: 4)
                            if let summary = library.summaries[course], summary.total > 0 {
                                Text("\(summary.done)/\(summary.total)")
                                    .font(.subheadline.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .navigationSplitViewColumnWidth(min: 230, ideal: 270, max: 340)
    }
}

/// Um curso nas Boas-vindas: o que ele ensina, quanto já foi feito e o próximo passo.
private struct CourseCard: View {
    @Environment(Library.self) private var library
    let course: CourseID
    let summary: CourseSummary?

    var body: some View {
        let lang = library.language
        Button { library.open(course) } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    CourseBadge(course, size: 38)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(course.title(lang)).font(.title3.weight(.semibold))
                        Text(course.tagline(lang))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                if let summary {
                    VStack(alignment: .leading, spacing: 6) {
                        ProgressView(value: summary.fraction)
                            .tint(course.color)
                            .accessibilityLabel(lang.t("Progress", "Progresso"))
                        HStack {
                            Text(lang.t("\(summary.done) of \(summary.total) ", "\(summary.done) de \(summary.total) ") + summary.unit)
                                .monospacedDigit()
                            Spacer()
                            Text(summary.started ? lang.t("Continue", "Continuar") : lang.t("Start", "Começar"))
                                .fontWeight(.semibold)
                                .foregroundStyle(course.color)
                        }
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        if let next = summary.next {
                            Text(lang.t("Next: ", "Próximo: ") + next)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
            .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.primary.opacity(0.08)))
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}
