import AppKit
import LearnCore
import LearnUI
import SwiftUI
import CodeCore

/// The Overview: where to continue, the map of the chapters (and guides), and the state of the tool.
struct OverviewView: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.colorScheme) private var scheme
    @Environment(\.pane) private var pane

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                heroHeader
                VStack(alignment: .leading, spacing: 24) {
                    if app.toolchainState.isMissing {
                        ToolchainMissing(compact: true)
                            .card()
                    }
                    continueCard
                    section(app.t("The course", "O curso"), chapters: app.course.lessons)
                    if !app.course.guides.isEmpty {
                        section(app.t("Deep guides", "Guias a fundo"),
                                subtitle: app.spec.guidesSubtitle?(app.language),
                                chapters: app.course.guides)
                    }
                    ShortcutCard(symbol: "square.and.pencil", title: app.t("Playground", "Rascunho"),
                                 text: app.spec.playgroundBlurb(app.language)) {
                        app.route = .playground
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

    /// Opening band in the course color with `backgroundExtensionEffect()`, giving depth under the
    /// sidebar's Liquid Glass in both themes.
    private var heroHeader: some View {
        let washOpacity = scheme == .dark ? 0.18 : 0.11
        return ZStack(alignment: .bottomLeading) {
            LinearGradient(
                stops: [
                    .init(color: app.spec.brand.opacity(washOpacity), location: 0),
                    .init(color: app.spec.brand.opacity(washOpacity * 0.55), location: 0.55),
                    .init(color: .clear, location: 1),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .backgroundExtensionEffect()

            VStack(alignment: .leading, spacing: 8) {
                Text(app.spec.id.title(app.language))
                    .font(Theme.display(scale))
                    .accessibilityAddTraits(.isHeader)
                    .tracking(-0.4)
                    .foregroundStyle(Theme.text)
                Text(app.spec.tagline(app.language))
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

    /// One to three chapters per row depending on the usable width and the text scale: below 620 pt
    /// a single column, so that the summaries aren't cut off.
    private var columns: Int {
        let width = pane.size.width / max(scale, 1)
        return width >= 1120 ? 3 : width >= 620 ? 2 : 1
    }

    private func section(_ title: String, subtitle: String? = nil, chapters: [Chapter]) -> some View {
        let columns = columns
        let rows = stride(from: 0, to: chapters.count, by: columns).map { Array(chapters[$0..<min($0 + columns, chapters.count)]) }
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(Theme.sectionTitle(min(scale, 1.45)))
                    .foregroundStyle(Theme.text)
                if let subtitle {
                    Text(subtitle)
                        .font(Theme.scaled(13, scale: scale, maxFactor: 1.45))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if columns == 1 {
                VStack(spacing: 12) {
                    ForEach(chapters) { chapter in
                        ChapterCard(chapter: chapter)
                    }
                }
            } else {
                Grid(horizontalSpacing: 14, verticalSpacing: 14) {
                    ForEach(rows, id: \.first?.id) { row in
                        GridRow {
                            ForEach(row) { chapter in ChapterCard(chapter: chapter) }
                            ForEach(row.count..<columns, id: \.self) { _ in Color.clear.gridCellUnsizedAxes([.horizontal, .vertical]) }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private var continueCard: some View {
        let unread = app.course.chapters.first { !app.progress.isRead($0.id) }
        if let next = app.nextExercise {
            let saved = app.progress.progress(next.id)
            if let chapter = app.nextReading {
                ShortcutCard(symbol: "book.fill",
                             title: (chapter.id == next.chapter ? app.t("Start: ", "Começar: ") : app.t("Read: ", "Ler: ")) + chapter.title,
                             text: chapter.summary, prominent: true) { app.route = .chapter(chapter.id) }
            } else {
                ShortcutCard(
                    symbol: "arrow.right.circle.fill",
                    title: app.t("Continue: ", "Continuar: ") + next.title,
                    text: saved.total > 0 && !saved.solved
                        ? app.language.tests(saved.passed, of: saved.total) + app.t(" passing.", " passando.")
                        : app.engine.kindLabel(next.kind, in: app.language) + ".",
                    prominent: true
                ) { app.route = .exercise(next.id) }
            }
        } else if let unread {
            ShortcutCard(symbol: "book.fill", title: app.t("Read: ", "Ler: ") + unread.title, text: unread.summary, prominent: true) {
                app.route = .chapter(unread.id)
            }
        } else {
            ShortcutCard(symbol: "checkmark.seal.fill", title: app.t("All solved", "Tudo resolvido"),
                         text: app.t("All \(app.course.exercises.count) exercises pass every test.",
                                     "Os \(app.course.exercises.count) exercícios passaram em todos os testes."), prominent: true) {
                app.route = .playground
            }
        }
    }
}

/// A chapter on the map: number, title, whether it was read, and a dot per exercise.
private struct ChapterCard: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @State private var hovering = false
    let chapter: Chapter

    var body: some View {
        Button { app.route = .chapter(chapter.id) } label: {
            VStack(alignment: .leading, spacing: 8) {
                // The read badge sits on top, without pushing the line: cards side by side start at
                // the same height, read or not.
                LabelText(app.shortName(chapter), color: app.spec.id.accessibleColor)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .trailing) {
                        if app.progress.isRead(chapter.id) {
                            Image(systemName: "book.closed.fill").foregroundStyle(Theme.pass).accessibilityLabel(app.t("read", "lido"))
                        }
                    }
                Text(chapter.title)
                    .font(Theme.scaled(15, scale: scale, maxFactor: 1.45, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text(chapter.summary)
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                HStack(spacing: 5) {
                    ForEach(chapter.exercises) { exercise in
                        let solved = app.progress.progress(exercise.id).solved
                        Group {
                            if solved {
                                Circle().fill(Theme.pass)
                            } else {
                                Circle().strokeBorder(Theme.tertiary, lineWidth: 1.25)
                            }
                        }
                        .frame(width: 8, height: 8)
                        .help(exercise.title)
                    }
                    Text(app.language.exercises(app.solvedCount(in: chapter), of: chapter.exercises.count))
                        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4))
                        .foregroundStyle(Theme.secondary)
                        .monospacedDigit()
                        .padding(.leading, 4)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .card(fill: hovering ? Theme.selection : Theme.fill)
            .contentShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .motionSafeAnimation(.easeOut(duration: 0.15), value: hovering)
        .accessibilityElement(children: .combine)
    }
}

/// A card that leads to a screen.
struct ShortcutCard: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @State private var hovering = false
    let symbol: String
    let title: String
    let text: String
    var prominent = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 14) {
                Image(systemName: symbol)
                    .font(.system(size: max(20 * min(scale, 1.35), 18)))
                    .foregroundStyle(prominent ? app.spec.id.accessibleColor : Theme.link)
                    .frame(width: 28)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(Theme.scaled(15, scale: scale, maxFactor: 1.45, weight: .semibold))
                        .foregroundStyle(Theme.text)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(text)
                        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.35, weight: .semibold))
                    .foregroundStyle(Theme.tertiary)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(fill: prominent ? app.spec.brand.opacity(hovering ? 0.15 : 0.1) : (hovering ? Theme.selection : Theme.fill))
            .contentShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .motionSafeAnimation(.easeOut(duration: 0.15), value: hovering)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// The Overview's panel: the tool, the progress, and how the course works.
struct OverviewInspector: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(app.spec.toolTitle(app.language)).font(Theme.panelTitle(scale)).accessibilityAddTraits(.isHeader)
                ToolchainStatus()
                VStack(alignment: .leading, spacing: 10) {
                    LabelText(app.t("Your progress", "Seu progresso"))
                    ProgressRow(app.t("Chapters read", "Capítulos lidos"), app.readCount(app.course.lessons), of: app.course.lessons.count)
                    if !app.course.guides.isEmpty {
                        ProgressRow(app.t("Deep guides read", "Guias a fundo lidos"), app.readCount(app.course.guides), of: app.course.guides.count)
                    }
                    ProgressRow(app.t("Exercises solved", "Exercícios resolvidos"), app.solvedCount, of: app.course.exercises.count)
                }
                VStack(alignment: .leading, spacing: 8) {
                    LabelText(app.t("How it works", "Como funciona"))
                    MarkdownText(text: app.spec.howItWorks(app.language), size: 13)
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollEdgeEffectStyle(.hard, for: .top)
    }
}

/// The tool found, or the search for it.
struct ToolchainStatus: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale

    var body: some View {
        switch app.toolchainState {
        case .searching:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(app.spec.searching(app.language))
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                    .foregroundStyle(Theme.secondary)
            }
        case .found(let toolchain):
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Label(toolchain.title, systemImage: "checkmark.circle.fill")
                        .font(Theme.scaled(13, scale: scale, maxFactor: 1.45, weight: .semibold))
                        .foregroundStyle(Theme.pass)
                    Text(Self.home(toolchain.location))
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.45, design: .monospaced))
                        .foregroundStyle(Theme.secondary)
                        .textSelection(.enabled)
                    Text(toolchain.note(in: app.language))
                        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                app.spec.toolchainExtra(toolchain)
            }
        case .missing(let outdated):
            VStack(alignment: .leading, spacing: 6) {
                Label(outdated.map { app.t("\($0.title) is too old", "\($0.title) é velho demais") } ?? app.spec.notFound(app.language),
                      systemImage: "exclamationmark.triangle.fill")
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.45, weight: .semibold))
                    .foregroundStyle(Theme.warn)
                Text(outdated.map { app.spec.install.tooOld($0)(app.language) }
                     ?? app.t("Looked in ", "Procurei em ") + app.spec.install.lookedIn().map(Self.home).joined(separator: ", ") + ".")
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .blocked(let toolchain, let prerequisite):
            VStack(alignment: .leading, spacing: 6) {
                Label(toolchain.title, systemImage: "checkmark.circle")
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.45, weight: .semibold))
                    .foregroundStyle(Theme.secondary)
                Text(Self.home(toolchain.location))
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.45, design: .monospaced))
                    .foregroundStyle(Theme.secondary)
                    .textSelection(.enabled)
                Label(prerequisite.title(app.language), systemImage: "exclamationmark.triangle.fill")
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.45, weight: .semibold))
                    .foregroundStyle(Theme.warn)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }
        }
    }

    static func home(_ path: String) -> String { path.replacingOccurrences(of: NSHomeDirectory(), with: "~") }
}

/// Without the tool there is nothing to run: how to install it, and a button to look again.
package struct ToolchainMissing: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    var compact = false

    package init(compact: Bool = false) { self.compact = compact }

    package var body: some View {
        let need = need
        VStack(alignment: .leading, spacing: 10) {
            Label(need.title, systemImage: "exclamationmark.triangle.fill")
                .font(Theme.scaled(13.5, scale: scale, maxFactor: 1.45, weight: .semibold))
                .foregroundStyle(Theme.warn)
            Text(need.explanation)
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let command = need.command {
                Text(command)
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.45, design: .monospaced))
                    .foregroundStyle(Theme.text)
                    .textSelection(.enabled)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.inlineCode, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            }
            HStack(spacing: 10) {
                if let command = need.command {
                    CopyButton(app.t("Copy the Command", "Copiar o comando"), text: command)
                }
                if let page = need.page {
                    Link(destination: page) { Label(app.t("Official Installer", "Instalador oficial"), systemImage: "arrow.down.circle") }
                }
                Button { Task { await app.lookAgain() } } label: {
                    Label(app.lookingAgain ? app.t("Looking…", "Procurando…") : app.t("Look Again", "Procurar de novo"), systemImage: "arrow.clockwise")
                }
                .disabled(app.lookingAgain)
                .help(app.t("After installing, looks for \(app.spec.tool) again without reopening the app",
                            "Depois de instalar, procura o \(app.spec.tool) outra vez sem reabrir o app"))
            }
            .controlSize(compact ? .small : .regular)
            if let looked {
                Text(looked)
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .onChange(of: looked) { _, text in
            if let text { AccessibilityNotification.Announcement(text).post() }
        }
        .padding(compact ? 14 : 20)
        .frame(maxWidth: compact ? .infinity : 560, alignment: .leading)
        .frame(maxWidth: .infinity, maxHeight: compact ? nil : .infinity)
    }

    private var looked: String? {
        app.stillMissingAt.map {
            let time = $0.formatted(.dateTime.hour().minute().second().locale(app.language.locale))
            return app.t("Looked again at \(time): the problem is still there.", "Procurei de novo às \(time): o problema continua.")
        }
    }

    /// What the card asks for: the language's tool, a newer one, or what it needs.
    private var need: (title: String, explanation: String, command: String?, page: URL?) {
        let install = app.spec.install
        let title = app.missingTool ?? app.spec.missing(app.language)
        switch app.toolchainState {
        case .blocked(_, let prerequisite):
            return (title, prerequisite.explanation(app.language), prerequisite.command, nil)
        case .missing(let outdated?):
            return (title, install.explanation(outdated)(app.language), install.command(), install.page)
        case .missing(nil), .searching, .found:
            return (title, install.explanation(nil)(app.language), install.command(), install.page)
        }
    }
}
