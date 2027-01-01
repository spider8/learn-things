import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// The opening screen: where to continue, the map of the parts, the recents and the database.
struct OverviewView: View {
    @Environment(CourseModel.self) private var app
    @Environment(Navigator.self) private var nav
    @Environment(\.textScale) private var scale

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                CourseHero(.sql, read: app.guide.ordered.count { app.progress.state.visitedChapters.contains($0.id) }, of: app.guide.ordered.count)
                VStack(alignment: .leading, spacing: 32) {
                    HStack(alignment: .top, spacing: 12) {
                        readingCard
                        practiceCard
                        ShortcutCard(
                            title: app.language.t("Query editor", "Editor de consultas"),
                            detail: app.language.t(
                                "Write SQL against the store database and inspect results and plans side by side.",
                                "Escreva SQL contra o banco store e veja resultado e plano lado a lado."
                            ),
                            symbol: "terminal",
                            color: Catalog.lab
                        ) { nav.go(.editor) }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    map
                    recents
                }
                .frame(maxWidth: Theme.overviewGridMaxWidth, alignment: .leading)
                .padding(.horizontal, 28)
                .padding(.top, 20)
                .padding(.bottom, 48)
            }
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .heroUnderToolbar()
    }

    private var map: some View {
        let read = app.progress.state.visitedChapters
        return PartMap(app.guide.parts.enumerated().map { index, part in
            let chapters = app.guide.chapters(inPart: index)
            return PartMap.Part(title: part.title, color: Catalog.color(ofPart: index),
                                read: chapters.count { read.contains($0.id) }, chapters: chapters.count) {
                nav.go(.chapter((chapters.first { !read.contains($0.id) } ?? chapters[0]).id))
            }
        })
    }

    private var readingCard: some View {
        let lang = app.language
        let chapters = app.guide.ordered
        let read = app.progress.state.visitedChapters
        let next = chapters.first { !read.contains($0.id) }
        let done = chapters.filter { read.contains($0.id) }.count
        return ShortcutCard(
            title: done == 0 ? lang.t("Start reading", "Começar a ler") : lang.t("Continue reading", "Continuar lendo"),
            detail: next.map { lang.t("Next: \($0.title).", "Próximo: \($0.title).") } ?? lang.t("You have gone through all chapters.", "Você passou por todos os capítulos."),
            symbol: "book",
            color: Catalog.fundamentals,
            progress: (done, chapters.count)
        ) { nav.go(.chapter((next ?? chapters[0]).id)) }
    }

    private var practiceCard: some View {
        let lang = app.language
        let exercises = app.book.exercises
        let next = exercises.first { !app.progress.progress($0.id).solved }
        let total = exercises.count
        return ShortcutCard(
            title: lang.t("Practice", "Praticar"),
            detail: next.map { lang.t("Next exercise: \($0.title).", "Próximo exercício: \($0.title).") }
                ?? lang.t("You finished the \(total) practice exercises.", "Você concluiu os \(total) exercícios de prática."),
            symbol: "chevron.left.forwardslash.chevron.right",
            color: Catalog.exercises,
            progress: app.practiceTally
        ) { nav.go(.exercise((next ?? exercises[0]).id)) }
    }

    private var recents: some View {
        let lang = app.language
        return VStack(alignment: .leading, spacing: 4) {
            LabelText(lang.t("Recent", "Recentes"))
                .padding(.horizontal, 10)
                .padding(.bottom, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .bottom) { Rectangle().fill(Theme.hairline).frame(height: 1) }
            let visits = app.progress.state.recent.compactMap { v in Route(key: v.route).map { ($0, v.at) } }
            if visits.isEmpty {
                Text(lang.t("What you open appears here.", "O que você abrir aparece aqui."))
                    .font(Theme.scaled(12, scale: scale))
                    .foregroundStyle(Theme.secondary)
                    .padding(10)
            }
            ForEach(visits, id: \.0) { route, date in
                RecentRow(
                    title: app.title(of: route),
                    section: app.section(of: route) ?? "",
                    symbol: symbol(route),
                    when: date
                ) { nav.go(route) }
            }
        }
    }

    private func symbol(_ route: Route) -> String {
        if case .exercise = route { return "chevron.left.forwardslash.chevron.right" }
        return app.catalog.item(for: route)?.item.symbol ?? "doc"
    }
}

private struct ShortcutCard: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let title: String
    let detail: String
    let symbol: String
    let color: Color
    var progress: (done: Int, total: Int)?
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top) {
                    Image(systemName: symbol)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 32, height: 32)
                        .background(color.gradient, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .environment(\.colorScheme, .light)
                    Spacer()
                    Image(systemName: "arrow.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Theme.secondary)
                        .frame(width: 20, height: 20)
                        .background(Theme.fill, in: .circle)
                }
                .padding(.bottom, 12)
                .accessibilityHidden(true)
                Text(title)
                    .font(Theme.cardTitle(scale))
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text(detail)
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.45))
                    .foregroundStyle(Theme.secondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                if let progress {
                    HStack(spacing: 8) {
                        ZeroSafeProgressBar(value: Double(progress.done), total: Double(max(progress.total, 1)), tint: color)
                            .accessibilityHidden(true)
                        Text(lang.t("\(progress.done) of \(progress.total)", "\(progress.done) de \(progress.total)"))
                            .font(Theme.scaled(11, scale: scale, maxFactor: 1.35, weight: .semibold))
                            .foregroundStyle(Theme.secondary)
                            .monospacedDigit()
                            .fixedSize()
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 168 * min(scale, 1.35), maxHeight: .infinity, alignment: .topLeading)
            .card(fill: hovering ? Theme.selection : Theme.fill)
            .contentShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel(title)
        .accessibilityValue(progress.map { lang.t("\($0.done) of \($0.total)", "\($0.done) de \($0.total)") } ?? "")
        .accessibilityHint(detail)
    }
}

private struct RecentRow: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let title: String
    let section: String
    let symbol: String
    let when: Date
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.35))
                    .foregroundStyle(Theme.secondary)
                    .frame(width: 18)
                    .accessibilityHidden(true)
                // Beside the title, the course part is only worth showing whole: "Cons…" says nothing.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) {
                        titleText.frame(minWidth: 160, alignment: .leading)
                        sectionText
                    }
                    .fixedSize()
                    VStack(alignment: .leading, spacing: 2) {
                        titleText
                        sectionText
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Text(when.formatted(.relative(presentation: .named).locale(lang.locale)))
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.35))
                    .foregroundStyle(Theme.secondary)
                    .monospacedDigit()
                    .fixedSize()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(minHeight: 34)
            .background(hovering ? Theme.hover : .clear, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }

    private var titleText: some View {
        Text(title)
            .font(Theme.scaled(13, scale: scale, maxFactor: 1.45, weight: .semibold))
            .foregroundStyle(Theme.text)
    }

    private var sectionText: some View {
        Text(section)
            .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
            .foregroundStyle(Theme.secondary)
    }
}

/// The Overview panel: the progress, the database and what happens to whatever runs on it.
struct OverviewInspector: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale

    var body: some View {
        let lang = app.language
        let guide = app.guideTally, practice = app.practiceTally
        let chapters = app.guide.ordered
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 10) {
                    LabelText(lang.t("Your progress", "Seu progresso"))
                    ProgressRow(lang.t("Chapters read", "Capítulos lidos"), chapters.count { app.isRead($0.id) }, of: chapters.count)
                    ProgressRow(lang.t("Guide exercises", "Exercícios do guia"), guide.done, of: guide.total)
                    ProgressRow(lang.t("Practice exercises", "Exercícios de prática"), practice.done, of: practice.total)
                }
                VStack(alignment: .leading, spacing: 8) {
                    LabelText(lang.t("The database", "O banco"))
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Circle().fill(app.db.isReady ? Theme.pass : app.db.hasFailed ? Theme.fail : Theme.warn).frame(width: 6, height: 6)
                            .accessibilityHidden(true)
                        Text(app.db.statusText).foregroundStyle(Theme.text)
                    }
                    Text(lang.t(
                        "The store database has \(app.info.storeTables.count) tables and \(app.info.extensions.count) extensions, on the PostgreSQL from Homebrew.",
                        "O banco store tem \(app.info.storeTables.count) tabelas e \(app.info.extensions.count) extensões, no PostgreSQL do Homebrew."
                    ))
                }
                VStack(alignment: .leading, spacing: 8) {
                    LabelText(lang.t("How it works", "Como funciona"))
                    Text(lang.t(
                        "Examples run inside a transaction that is rolled back at the end, unless the example says otherwise. Every exercise check starts from a fresh copy of the original database.",
                        "Os exemplos rodam numa transação desfeita ao final, salvo quando o exemplo diz o contrário. Cada correção começa de uma cópia nova do banco original."
                    ))
                }
            }
            .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
            .foregroundStyle(Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollEdgeEffectStyle(.hard, for: .top)
    }
}
