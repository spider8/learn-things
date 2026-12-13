import AppKit
import LearnCore
import LearnUI
import SwiftUI
import CodeCore

/// As Boas-vindas: por onde continuar, o mapa dos capítulos (e dos guias) e o estado da ferramenta.
struct WelcomeView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.library) private var library

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Learn \(app.spec.name)").font(Theme.display()).tracking(-0.4).foregroundStyle(Theme.text)
                        Text(app.spec.tagline(app.language))
                            .font(.title3)
                            .foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 12)
                    languageSwitcher
                }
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
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            .frame(maxWidth: 1000, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
    }

    /// O mesmo menu Idioma da barra de menus, à mão na primeira tela.
    private var languageSwitcher: some View {
        Menu {
            Picker(app.t("Language", "Idioma"), selection: Binding(get: { app.language }, set: { library.setLanguage($0) })) {
                ForEach(AppLanguage.allCases) { language in
                    Text(language.displayName).tag(language)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Label(app.language.displayName, systemImage: "globe")
                .labelStyle(.titleAndIcon)
        }
        .menuStyle(.button)
        .fixedSize()
        .help(app.t("Switch language", "Trocar o idioma"))
    }

    /// Dois capítulos por linha, numa `Grid`: só ela dá a altura da linha aos dois cartões.
    private func section(_ title: String, subtitle: String? = nil, chapters: [Chapter]) -> some View {
        let rows = stride(from: 0, to: chapters.count, by: 2).map { Array(chapters[$0..<min($0 + 2, chapters.count)]) }
        return VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.title3.bold()).foregroundStyle(Theme.text)
                if let subtitle {
                    Text(subtitle).font(.callout).foregroundStyle(Theme.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            Grid(horizontalSpacing: 12, verticalSpacing: 12) {
                ForEach(rows, id: \.first?.id) { row in
                    GridRow {
                        ForEach(row) { chapter in ChapterCard(chapter: chapter) }
                        if row.count == 1 { Color.clear.gridCellUnsizedAxes([.horizontal, .vertical]) }
                    }
                }
            }
        }
    }

    @ViewBuilder private var continueCard: some View {
        let unread = app.course.chapters.first { !app.progress.isRead($0.id) }
        if let next = app.nextExercise {
            let saved = app.progress.progress(next.id)
            let chapter = app.course.chapter(id: next.chapter)
            // Quem ainda não leu o capítulo do próximo exercício começa pela leitura.
            if let chapter, !app.progress.isRead(chapter.id), saved.code == nil {
                ShortcutCard(symbol: "book.fill", title: app.t("Start: ", "Começar: ") + chapter.title,
                             text: chapter.summary, prominent: true) { app.route = .chapter(chapter.id) }
            } else {
                ShortcutCard(
                    symbol: "arrow.right.circle.fill",
                    title: app.t("Continue: ", "Continuar: ") + next.title,
                    text: saved.total > 0 && !saved.solved
                        ? app.t("\(saved.passed) of \(saved.total) tests passing. ", "\(saved.passed) de \(saved.total) testes passando. ") + next.concept + "."
                        : "\(app.engine.kindLabel(next.kind, in: app.language)): \(next.concept).",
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

/// Um capítulo no mapa: número, título, se foi lido e um ponto por exercício.
private struct ChapterCard: View {
    @Environment(AppModel.self) private var app
    let chapter: Chapter

    var body: some View {
        Button { app.route = .chapter(chapter.id) } label: {
            VStack(alignment: .leading, spacing: 8) {
                // O selo de lido fica por cima, sem empurrar a linha: os cartões lado a lado
                // começam na mesma altura, lidos ou não.
                LabelText(app.shortName(chapter), color: Theme.link)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .trailing) {
                        if app.progress.isRead(chapter.id) {
                            Image(systemName: "book.closed.fill").foregroundStyle(Theme.pass).accessibilityLabel(app.t("read", "lido"))
                        }
                    }
                Text(chapter.title).font(.title3.weight(.semibold)).foregroundStyle(Theme.text)
                Text(chapter.summary)
                    .font(.callout)
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                HStack(spacing: 5) {
                    ForEach(chapter.exercises) { exercise in
                        Circle()
                            .fill(app.progress.progress(exercise.id).solved ? Theme.pass : Theme.hairline)
                            .frame(width: 8, height: 8)
                            .help(exercise.title)
                    }
                    Text(app.t("\(app.solvedCount(in: chapter)) of \(chapter.exercises.count) exercises",
                               "\(app.solvedCount(in: chapter)) de \(chapter.exercises.count) exercícios"))
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondary)
                        .monospacedDigit()
                        .padding(.leading, 4)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .card()
            .contentShape(RoundedRectangle(cornerRadius: Theme.cardRadius))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

/// Um cartão que leva a uma tela.
struct ShortcutCard: View {
    @Environment(AppModel.self) private var app
    let symbol: String
    let title: String
    let text: String
    var prominent = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: symbol)
                    .font(.title2)
                    .foregroundStyle(prominent ? app.spec.brand : Theme.link)
                    .frame(width: 28)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.title3.weight(.semibold)).foregroundStyle(Theme.text)
                    Text(text)
                        .font(.callout)
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.callout.weight(.semibold)).foregroundStyle(Theme.tertiary)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(fill: prominent ? app.spec.brand.opacity(0.1) : Theme.fill)
            .contentShape(RoundedRectangle(cornerRadius: Theme.cardRadius))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// O painel das Boas-vindas: a ferramenta, o progresso e como o app funciona.
struct WelcomeInspector: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(app.spec.toolTitle(app.language)).font(Theme.panelTitle)
                ToolchainStatus()
                VStack(alignment: .leading, spacing: 8) {
                    LabelText(app.t("Your progress", "Seu progresso"))
                    progressRow(app.t("Chapters read", "Capítulos lidos"), app.course.chapters.filter { app.progress.isRead($0.id) }.count, app.course.chapters.count)
                    progressRow(app.t("Exercises solved", "Exercícios resolvidos"), app.solvedCount, app.course.exercises.count)
                }
                VStack(alignment: .leading, spacing: 8) {
                    LabelText(app.t("How it works", "Como funciona"))
                    MarkdownText(text: app.spec.howItWorks(app.language), size: 13)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
    }

    private func progressRow(_ title: String, _ done: Int, _ total: Int) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title).foregroundStyle(Theme.prose)
                Spacer()
                Text(app.t("\(done) of \(total)", "\(done) de \(total)")).foregroundStyle(Theme.secondary).monospacedDigit()
            }
            .font(.callout)
            ProgressView(value: Double(done), total: Double(max(total, 1)))
                .tint(Theme.pass)
                .accessibilityLabel(title)
                .accessibilityValue(app.t("\(done) of \(total)", "\(done) de \(total)"))
        }
    }
}

/// A ferramenta encontrada, ou a procura por ela.
struct ToolchainStatus: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        switch app.toolchainState {
        case .searching:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(app.spec.searching(app.language)).foregroundStyle(Theme.secondary)
            }
        case .found(let toolchain):
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Label(toolchain.title, systemImage: "checkmark.circle.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Theme.pass)
                    Text(Self.home(toolchain.location))
                        .font(.callout.monospaced())
                        .foregroundStyle(Theme.secondary)
                        .textSelection(.enabled)
                    Text(toolchain.note(in: app.language))
                        .font(.callout)
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                app.spec.toolchainExtra(toolchain)
            }
        case .missing(let outdated):
            VStack(alignment: .leading, spacing: 6) {
                Label(outdated.map { app.t("\($0.title) is too old", "\($0.title) é velho demais") } ?? app.spec.notFound(app.language),
                      systemImage: "exclamationmark.triangle.fill")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Theme.warn)
                Text(outdated.map { app.spec.install.tooOld($0)(app.language) }
                     ?? app.t("Looked in ", "Procurei em ") + app.spec.install.lookedIn().map(Self.home).joined(separator: ", ") + ".")
                    .font(.callout)
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    static func home(_ path: String) -> String { path.replacingOccurrences(of: NSHomeDirectory(), with: "~") }
}

/// Sem a ferramenta não há o que rodar: como instalar, e um botão para procurar de novo.
package struct ToolchainMissing: View {
    @Environment(AppModel.self) private var app
    var compact = false

    package init(compact: Bool = false) { self.compact = compact }

    package var body: some View {
        let install = app.spec.install
        VStack(alignment: .leading, spacing: 10) {
            Label(outdated == nil ? app.spec.missing(app.language) : app.t("The installed \(app.spec.name) is too old", "O \(app.spec.name) instalado é velho demais"),
                  systemImage: "exclamationmark.triangle.fill")
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.warn)
            Text(install.explanation(outdated)(app.language))
                .font(.callout)
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let command = install.command {
                Text(command)
                    .font(.callout.monospaced())
                    .foregroundStyle(Theme.text)
                    .textSelection(.enabled)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.inlineCode, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            }
            HStack(spacing: 10) {
                if let command = install.command {
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(command, forType: .string)
                    } label: { Label(app.t("Copy the Command", "Copiar o comando"), systemImage: "doc.on.doc") }
                }
                if let page = install.page {
                    Link(destination: page) { Label(app.t("Official Installer", "Instalador oficial"), systemImage: "arrow.down.circle") }
                }
                Button { Task { await app.findToolchain() } } label: {
                    Label(app.t("Look Again", "Procurar de novo"), systemImage: "arrow.clockwise")
                }
                .help(app.t("After installing, looks for \(app.spec.tool) again without reopening the app",
                            "Depois de instalar, procura o \(app.spec.tool) outra vez sem reabrir o app"))
            }
            .controlSize(compact ? .small : .regular)
        }
        .padding(compact ? 12 : 20)
        .frame(maxWidth: compact ? .infinity : 560, alignment: .leading)
        .frame(maxWidth: .infinity, maxHeight: compact ? nil : .infinity)
    }

    private var outdated: (any CodeToolchain)? {
        if case .missing(let old) = app.toolchainState { old } else { nil }
    }
}
