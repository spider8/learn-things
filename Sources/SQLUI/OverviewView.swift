import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// A tela de abertura: uma consulta desfocada ao fundo, três atalhos e os recentes.
struct OverviewView: View {
    @Environment(CourseModel.self) private var app
    @Environment(Navigator.self) private var nav
    @Environment(\.colorScheme) private var scheme
    @Environment(\.textScale) private var scale

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                hero
                VStack(alignment: .leading, spacing: 32) {
                    HStack(alignment: .top, spacing: 12) {
                        readingCard
                        practiceCard
                        ShortcutCard(
                            title: app.language.t("Query editor", "Editor de consultas"),
                            detail: app.language.t(
                                "Write SQL against the loja database and inspect results and plans side by side.",
                                "Escreva SQL contra o banco loja e veja resultado e plano lado a lado."
                            ),
                            symbol: "terminal",
                            color: Catalog.lab
                        ) { nav.go(.editor) }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    recents
                    databaseLine
                }
                .frame(maxWidth: Theme.overviewGridMaxWidth, alignment: .leading)
                .padding(.horizontal, 28)
                .padding(.top, 20)
                .padding(.bottom, 48)
            }
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        // A imagem do topo vai até a borda da janela: aqui não há barra para proteger do texto.
        .scrollEdgeEffectHidden(true, for: .top)
        .ignoresSafeArea(edges: .top)
        .background(Self.canvas)
    }

    /// O banco por trás de tudo, numa linha: com o painel fora da Visão geral, é aqui que ele
    /// aparece.
    private var databaseLine: some View {
        let lang = app.language
        return HStack(alignment: .firstTextBaseline, spacing: 8) {
            Circle()
                .fill(app.db.isReady ? Theme.pass : Theme.warn)
                .frame(width: 6, height: 6)
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] + 3 }
            Text(lang.t(
                "Embedded PostgreSQL \(app.db.version) · loja database with \(app.info.storeTables.count) tables and \(app.info.extensions.count) extensions · examples run inside a rolled-back transaction unless noted otherwise",
                "PostgreSQL \(app.db.version) embutido · banco loja com \(app.info.storeTables.count) tabelas e \(app.info.extensions.count) extensões · tudo roda numa transação desfeita ao final, salvo quando o exemplo diz o contrário"
            ))
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(Theme.scaled(12, scale: scale))
        .foregroundStyle(Theme.secondary)
        .padding(.horizontal, 10)
    }

    /// O fundo da tela; o degradê do topo termina nele.
    private static let canvas = Color(nsColor: .windowBackgroundColor)
    private static let heroBackdrop = Color.adaptive(dark: 0x20232C, light: 0xE4E8F1)

    private var hero: some View {
        ZStack {
            Self.heroBackdrop
                .overlay {
                    HStack(spacing: 64) {
                        ForEach(Array(Self.glyphs.enumerated()), id: \.offset) { _, glyph in
                            Text(glyph.0).foregroundStyle(glyph.1)
                        }
                    }
                    .font(.system(size: 300, weight: .bold, design: .monospaced))
                    .fixedSize()
                    .blur(radius: 34)
                    .opacity(scheme == .dark ? 0.6 : 0.4)
                    .offset(y: 10)
                    .allowsHitTesting(false)
                }
            LinearGradient(stops: [.init(color: .clear, location: 0.4), .init(color: Self.canvas, location: 1)], startPoint: .top, endPoint: .bottom)
            VStack(spacing: 6) {
                Text(CourseID.sql.title(app.language))
                    .font(Theme.display(min(scale, 1.45)))
                    .tracking(-0.4)
                    .foregroundStyle(Theme.text)
                Text(CourseID.sql.tagline(app.language))
                    .font(Theme.scaled(16, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 28)
            .offset(y: 26)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 340)
        .clipped()
        .backgroundExtensionEffect()
    }

    /// SELECT * FROM t, cada pedaço na cor do seu tipo de token.
    private static let glyphs: [(String, Color)] = [
        ("SEL", TokenPalette.keyword), ("*", TokenPalette.op), ("FR", TokenPalette.keyword),
        ("t", TokenPalette.identifier), (";", TokenPalette.punctuation),
    ]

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
                    .lineLimit(6)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                if let progress {
                    HStack(spacing: 8) {
                        ZeroSafeProgressBar(value: Double(progress.done), total: Double(max(progress.total, 1)), tint: color)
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
                Text(title)
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.45, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .frame(minWidth: 160, alignment: .leading)
                    .lineLimit(1)
                    .layoutPriority(1)
                Text(section)
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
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
}
