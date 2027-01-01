import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// The opening screen: where to continue, the map of the parts and the recent ones.
struct OverviewView: View {
    @Environment(CourseModel.self) private var app
    @Environment(Navigator.self) private var nav
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane

    var body: some View {
        let chapters = Catalog.chapters(for: app.language)
        // There are three cards: an adaptive grid would open empty columns in a wide window.
        let card = 196 * min(scale, 1.25) + 12
        let columns = min(3, max(1, Int((pane.width(upTo: Theme.overviewGridMaxWidth, margins: 56) + 12) / card)))
        ScrollView {
            VStack(spacing: 0) {
                CourseHero(.parsers, read: chapters.count(where: isRead), of: chapters.count)
                VStack(alignment: .leading, spacing: 32) {
                    LazyVGrid(
                        columns: Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: columns),
                        alignment: .leading,
                        spacing: 12
                    ) {
                        readingCard
                        practiceCard
                        ShortcutCard(
                            title: app.t("Build a parser", "Construir um parser"),
                            detail: app.t(
                                "Write an expression and watch the tree grow, token by token.",
                                "Escreva uma expressão e veja a árvore nascer, token por token."
                            ),
                            symbol: "hammer",
                            color: Theme.brand
                        ) { nav.go(.bench) }
                    }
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

    private func isRead(_ item: NavItem) -> Bool {
        if case .chapter(let id) = item.route { app.isRead(id) } else { false }
    }

    private var map: some View {
        let sections = Catalog.readingSections(for: app.language) + Catalog.toolSections(for: app.language)
        return PartMap(sections.map { section in
            let chapters = section.items.filter { if case .chapter = $0.route { true } else { false } }
            return PartMap.Part(title: section.title, color: section.color, read: chapters.count(where: isRead), chapters: chapters.count) {
                nav.go((chapters.first { !isRead($0) } ?? chapters[0]).route)
            }
        })
    }

    private var readingCard: some View {
        let chapters = Catalog.chapters(for: app.language)
        let next = chapters.first { !isRead($0) }
        let done = chapters.count(where: isRead)
        return ShortcutCard(
            title: done == 0 ? app.t("Start reading", "Começar a ler") : app.t("Continue reading", "Continuar lendo"),
            detail: next.map { app.t("Next: \($0.title).", "Próximo: \($0.title).") }
                ?? app.t("You've gone through every chapter.", "Você passou por todos os capítulos."),
            symbol: "book",
            color: Color(hex: 0xE8903A),
            progress: (done, chapters.count)
        ) { nav.go(next?.route ?? chapters[0].route) }
    }

    private var practiceCard: some View {
        let exercises = app.book.exercises
        let next = exercises.first { !app.progress.progress($0.id).solved }
        let solved = exercises.filter { app.progress.progress($0.id).solved }.count
        return ShortcutCard(
            title: app.t("Practice", "Praticar"),
            detail: next.map { app.t("Next exercise: \($0.title).", "Próximo exercício: \($0.title).") }
                ?? app.t("All exercises solved.", "Todos os exercícios resolvidos."),
            symbol: "chevron.left.forwardslash.chevron.right",
            color: Color(hex: 0xC15AF0),
            progress: (solved, exercises.count)
        ) { nav.go(.exercise((next ?? exercises[0]).id)) }
    }

    private var recents: some View {
        VStack(alignment: .leading, spacing: 4) {
            LabelText(app.t("Recent", "Recentes"))
                .padding(.horizontal, 10)
                .padding(.bottom, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .bottom) { Rectangle().fill(Theme.hairline).frame(height: 1) }
            let visits = app.progress.state.recent.compactMap { v in Route(key: v.route).map { ($0, v.at) } }
            if visits.isEmpty {
                Text(app.t("Items you open will appear here.", "O que você abrir aparece aqui."))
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
        return Catalog.item(for: route, language: app.language)?.item.symbol ?? "doc"
    }
}

private struct ShortcutCard: View {
    @Environment(CourseModel.self) private var app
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
                        .font(Theme.scaled(15, scale: scale, maxFactor: 1.3, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 32, height: 32)
                        .background(color, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
                    Spacer()
                    Image(systemName: "arrow.right")
                        .font(Theme.scaled(10, scale: scale, maxFactor: 1.2, weight: .bold))
                        .foregroundStyle(Theme.secondary)
                        .frame(width: 20, height: 20)
                        .background(Theme.fillHover, in: Circle())
                }
                .padding(.bottom, 12)
                Text(title)
                    .font(Theme.cardTitle(scale))
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text(detail)
                    .font(Theme.scaled(12, scale: scale))
                    .foregroundStyle(Theme.secondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                if let progress {
                    HStack(spacing: 8) {
                        ZeroSafeProgressBar(
                            value: Double(progress.done),
                            total: Double(max(progress.total, 1)),
                            tint: color,
                            height: 4
                        )
                        .accessibilityHidden(true)
                        Text(app.t("\(progress.done) of \(progress.total)", "\(progress.done) de \(progress.total)"))
                            .font(Theme.scaled(11, scale: scale, maxFactor: 1.3, weight: .semibold))
                            .foregroundStyle(Theme.secondary)
                            .monospacedDigit()
                            .fixedSize()
                    }
                    .padding(.top, 4)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 168 * min(scale, 1.3), alignment: .topLeading)
            .card(fill: hovering ? Theme.fillHover : Theme.fill)
            .contentShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel(title)
        .accessibilityValue(progress.map { app.t("\($0.done) of \($0.total)", "\($0.done) de \($0.total)") } ?? "")
        .accessibilityHint(detail)
    }
}

private struct RecentRow: View {
    @Environment(CourseModel.self) private var app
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
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.3))
                    .foregroundStyle(Theme.secondary)
                    .frame(width: 18)
                Text(title)
                    .font(Theme.scaled(13, scale: scale, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                    .layoutPriority(1)
                if !section.isEmpty {
                    Text(section)
                        .font(Theme.scaled(12, scale: scale))
                        .foregroundStyle(Theme.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Text(when.formatted(.relative(presentation: .named).locale(app.language.locale)))
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.3))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(minHeight: 34)
            .background(hovering ? Theme.fill : .clear, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

/// The Overview panel: the progress and what belongs to whom in the course.
struct OverviewInspector: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale

    var body: some View {
        let chapters = Catalog.chapters(for: app.language)
        let exercises = app.book.exercises
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 10) {
                    LabelText(app.t("Your progress", "Seu progresso"))
                    ProgressRow(app.t("Chapters read", "Capítulos lidos"), chapters.count {
                        if case .chapter(let id) = $0.route { app.isRead(id) } else { false }
                    }, of: chapters.count)
                    ProgressRow(app.t("Exercises solved", "Exercícios resolvidos"), exercises.count { app.progress.progress($0.id).solved }, of: exercises.count)
                }
                VStack(alignment: .leading, spacing: 8) {
                    LabelText(app.t("How it works", "Como funciona"))
                    Text(app.t(
                        "The chapters explain one technique at a time, with diagrams you step through. In the exercises you write the parser yourself, and the tests run on your code. The bench takes any calculator expression apart with three techniques. In calc.gram you write a grammar and see its analysis and diagrams; the bench takes only one thing from it, whether it is left-recursive.",
                        "Os capítulos explicam uma técnica por vez, com diagramas que você avança passo a passo. Nos exercícios você escreve o parser, e os testes rodam o seu código. A bancada desmonta qualquer expressão da calculadora com três técnicas. No calc.gram você escreve uma gramática e vê a análise e os diagramas dela; a bancada só aproveita uma coisa de lá, se há recursão à esquerda."
                    ))
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollEdgeEffectStyle(.hard, for: .top)
    }
}
