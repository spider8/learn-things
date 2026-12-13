import LearnCore
import LearnUI
import SwiftUI
import ShellCore

/// Um capítulo: corpo em serifa numa coluna de 600 pt (cerca de 70 caracteres por linha), com
/// os exemplos executáveis no meio do texto e os exercícios no fim.
struct ChapterView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.textScale) private var scale
    let chapter: Chapter

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    Divider().padding(.top, 24 * scale).padding(.bottom, 26 * scale)
                    MarkdownText(text: chapter.text, size: 17, design: .serif, leading: 0.45)
                        .environment(\.runsExamples, true)
                    footer
                }
                .frame(maxWidth: 600 * scale, alignment: .leading)
                .padding(.horizontal, 40)
                .padding(.top, 28)
                .padding(.bottom, 48)
                .frame(maxWidth: .infinity)
            }
            .scrollEdgeEffectStyle(.hard, for: .top)
            .onChange(of: app.readingJump) { _, heading in
                guard let heading else { return }
                withAnimation(.smooth) { proxy.scrollTo(heading, anchor: .top) }
                app.readingJump = nil
            }
            .task {
                // Um pedido feito antes de a página existir (`-anchor`, ou um clique que trocou de
                // capítulo): espera o texto montar e rola.
                guard let heading = app.readingJump else { return }
                try? await Task.sleep(for: .milliseconds(250))
                proxy.scrollTo(heading, anchor: .top)
                app.readingJump = nil
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                LabelText(app.eyebrow(chapter), color: Theme.link)
                if app.progress.isRead(chapter.id) {
                    Pill(text: app.t("Read", "Lido"), color: Theme.pass, symbol: "checkmark")
                }
            }
            .frame(height: 20)
            Text(chapter.title)
                .font(Theme.display(scale))
                .tracking(-0.4)
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 8 * scale)
            Text(chapter.summary)
                .font(.system(size: 18 * scale, design: .serif).italic())
                .foregroundStyle(Theme.secondary)
                .lineSpacing(7 * scale)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 16 * scale)
        }
    }

    /// O fim do capítulo: os exercícios dele, e o caminho para o próximo.
    private var footer: some View {
        VStack(alignment: .leading, spacing: 14) {
            Divider().padding(.top, 32 * scale)
            if !chapter.exercises.isEmpty {
                Text(app.t("Practice", "Pratique"))
                    .font(.system(size: 20 * scale, weight: .bold))
                    .foregroundStyle(Theme.text)
                    .accessibilityAddTraits(.isHeader)
                VStack(spacing: 0) {
                    ForEach(Array(chapter.exercises.enumerated()), id: \.element.id) { i, exercise in
                        if i > 0 { Divider().overlay(Theme.hairline) }
                        ExerciseLink(exercise: exercise)
                    }
                }
                .card()
            }
            if let next = nextChapter {
                Button { app.route = .chapter(next.id) } label: {
                    Label((next.part == .course ? app.t("Next chapter: ", "Próximo capítulo: ") : app.t("Next guide: ", "Próximo guia: ")) + next.title,
                          systemImage: "arrow.right")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .padding(.top, 8)
            }
        }
        // O VStack não é preguiçoso: onAppear dispararia ao abrir. Lido é quem chegou ao fim.
        .onScrollVisibilityChange(threshold: 0.3) { visible in
            if visible { app.progress.markRead(chapter.id) }
        }
    }

    private var nextChapter: Chapter? {
        let all = app.course.chapters
        guard let i = all.firstIndex(of: chapter), i + 1 < all.count else { return nil }
        return all[i + 1]
    }
}

/// Uma linha que abre um exercício, com o estado dele.
private struct ExerciseLink: View {
    @Environment(AppModel.self) private var app
    let exercise: Exercise

    var body: some View {
        let saved = app.progress.progress(exercise.id)
        Button { app.route = .exercise(exercise.id) } label: {
            HStack(spacing: 12) {
                Image(systemName: saved.solved ? "checkmark.circle.fill" : exercise.kind.symbol)
                    .foregroundStyle(saved.solved ? Theme.pass : Theme.link)
                    .frame(width: 20)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(exercise.title).font(.body.weight(.semibold)).foregroundStyle(Theme.text)
                    Text("\(exercise.kind.label(app.language)) · \(exercise.concept)")
                        .font(.callout)
                        .foregroundStyle(Theme.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.callout.weight(.semibold)).foregroundStyle(Theme.tertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(exercise.title), " + (saved.solved ? app.t("solved", "resolvido") : exercise.kind.label(app.language)))
    }
}

/// O painel de um capítulo: as seções dele, que levam até o título, e os exercícios.
struct ChapterInspector: View {
    @Environment(AppModel.self) private var app
    let chapter: Chapter

    var body: some View {
        let headings = MarkdownText.blocks(chapter.text).compactMap { block -> String? in
            if case .heading(let text) = block { text } else { nil }
        }
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 2) {
                    LabelText(chapter.part == .course ? app.t("In this chapter", "Neste capítulo") : app.t("In this guide", "Neste guia")).padding(.bottom, 6)
                    ForEach(headings, id: \.self) { heading in
                        row(heading) { app.readingJump = heading }
                    }
                }
                if !chapter.exercises.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        LabelText(app.t("Exercises · \(app.solvedCount(in: chapter)) of \(chapter.exercises.count)", "Exercícios · \(app.solvedCount(in: chapter)) de \(chapter.exercises.count)")).padding(.bottom, 6)
                        ForEach(chapter.exercises) { exercise in
                            row(exercise.title, done: app.progress.progress(exercise.id).solved) {
                                app.route = .exercise(exercise.id)
                            }
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    LabelText(app.t("The examples", "Os exemplos"))
                    MarkdownText(text: app.t("Every shell block has **Run**: bash runs it right there, in a temporary folder with the course's sample files (\(app.course.data.map { "`\($0.name)`" }.joined(separator: ", "))). When the block ends in a pipeline, **Stages** shows what comes out after each command. To play with an example, open it in the Playground.",
                                             "Cada bloco de shell tem **Executar**: o bash roda ali mesmo, numa pasta temporária com os arquivos de exemplo do curso (\(app.course.data.map { "`\($0.name)`" }.joined(separator: ", "))). Quando o bloco termina num pipeline, **Etapas** mostra o que sai depois de cada comando. Para mexer num exemplo, abra-o no Rascunho."), size: 13)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
    }

    private func row(_ title: String, done: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title)
                    .font(.body)
                    .foregroundStyle(Theme.prose)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 4)
                if done {
                    Image(systemName: "checkmark")
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(Theme.pass)
                        .accessibilityLabel(app.t("solved", "resolvido"))
                }
            }
            .padding(.vertical, 4)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
