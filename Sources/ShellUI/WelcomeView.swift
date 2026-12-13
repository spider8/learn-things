import AppKit
import LearnCore
import LearnUI
import SwiftUI
import ShellCore

/// As Boas-vindas: por onde continuar, o mapa dos capítulos e dos guias.
struct WelcomeView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.library) private var library

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Learn Shell").font(Theme.display()).tracking(-0.4).foregroundStyle(Theme.text)
                        Text(app.t("Shell scripting with bash at your side: every example runs, every exercise runs your script against its tests",
                                   "Shell script com o bash ao lado: cada exemplo roda, cada exercício roda o seu script contra os testes"))
                            .font(.title3)
                            .foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 12)
                    languageSwitcher
                }
                continueCard
                section(app.t("The course", "O curso"), chapters: app.course.lessons)
                if !app.course.guides.isEmpty {
                    section(app.t("Deep guides", "Guias a fundo"),
                            subtitle: app.t("One tool at a time, for searching, cutting, sorting and rewriting text: to read after the course, or to look things up.",
                                            "Uma ferramenta de cada vez, para buscar, recortar, ordenar e reescrever texto: para ler depois do curso, ou para consultar."),
                            chapters: app.course.guides)
                }
                ShortcutCard(symbol: "square.and.pencil", title: app.t("Playground", "Rascunho"),
                             text: app.t("A script of your own, with standard input, arguments and the sample files, to try ideas and read bash's errors calmly.",
                                         "Um script só seu, com entrada padrão, argumentos e os arquivos de exemplo, para testar ideias e ler os erros do bash com calma.")) {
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
                        : "\(next.kind.label(app.language)): \(next.concept).",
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
                    .foregroundStyle(prominent ? Theme.brand : Theme.link)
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
            .card(fill: prominent ? Theme.brand.opacity(0.1) : Theme.fill)
            .contentShape(RoundedRectangle(cornerRadius: Theme.cardRadius))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// O painel das Boas-vindas: o shell, o progresso e como o app funciona.
struct WelcomeInspector: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(app.t("The shell", "O shell")).font(Theme.panelTitle)
                ShellStatus()
                VStack(alignment: .leading, spacing: 8) {
                    LabelText(app.t("Your progress", "Seu progresso"))
                    progressRow(app.t("Chapters read", "Capítulos lidos"), app.course.chapters.filter { app.progress.isRead($0.id) }.count, app.course.chapters.count)
                    progressRow(app.t("Exercises solved", "Exercícios resolvidos"), app.solvedCount, app.course.exercises.count)
                }
                VStack(alignment: .leading, spacing: 8) {
                    LabelText(app.t("How it works", "Como funciona"))
                    MarkdownText(text: app.t("""
                    - The chapters explain with examples that run on the spot; the ones ending in a pipeline can be run stage by stage.
                    - Each exercise is a script: fix it, write it or predict what it prints. Each test runs it with its own arguments, input and files.
                    - The most common bash errors come with a short explanation.
                    - After the course, the deep guides cover grep, sed, awk and the other text tools one by one.
                    """, """
                    - Os capítulos explicam com exemplos que rodam na hora; os que terminam num pipeline rodam etapa por etapa.
                    - Cada exercício é um script: conserte, escreva ou preveja o que ele imprime. Cada teste roda o script com os seus argumentos, entrada e arquivos.
                    - Os erros mais comuns do bash vêm com uma explicação em português.
                    - Depois do curso, os guias a fundo tratam do grep, do sed, do awk e das outras ferramentas de texto, uma a uma.
                    """), size: 13)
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

/// O bash em uso e o ShellCheck, se houver.
struct ShellStatus: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        if let shell = app.shell {
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Label("bash \(shell.shortVersion)", systemImage: "checkmark.circle.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Theme.pass)
                    Text(ShellInfo.bash).font(.callout.monospaced()).foregroundStyle(Theme.secondary)
                    Text(app.t("The bash that comes with macOS: nothing to install. The text tools are the BSD ones in /usr/bin.",
                               "O bash que vem com o macOS: nada para instalar. As ferramentas de texto são as BSD de /usr/bin."))
                        .font(.callout)
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                VStack(alignment: .leading, spacing: 4) {
                    if let version = shell.shellcheckVersion, let path = shell.shellcheck {
                        Label("ShellCheck \(version)", systemImage: "checkmark.circle.fill")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Theme.pass)
                        Text(Self.home(path.path)).font(.callout.monospaced()).foregroundStyle(Theme.secondary)
                    } else {
                        Label(app.t("ShellCheck not found", "ShellCheck não encontrado"), systemImage: "minus.circle")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Theme.secondary)
                        Text(LocalizedStringKey(app.t("Optional. It points out likely bugs in the Playground. Install it with `\(ShellInfo.shellcheckInstallCommand)`.",
                                                      "Opcional. Ele aponta defeitos prováveis no Rascunho. Instale com `\(ShellInfo.shellcheckInstallCommand)`.")))
                            .font(.callout)
                            .foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        } else {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(app.t("Looking at the shell…", "Olhando o shell…")).foregroundStyle(Theme.secondary)
            }
        }
    }

    static func home(_ path: String) -> String { path.replacingOccurrences(of: NSHomeDirectory(), with: "~") }
}
