import LearnCore
import LearnUI
import SwiftUI
import RustCore

/// O painel da direita num exercício: o enunciado, as dicas abertas uma de cada vez e o
/// capítulo de onde ele vem.
struct ExerciseInspector: View {
    @Environment(AppModel.self) private var app
    let session: ExerciseSession
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let exercise = session.exercise
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 8) {
                        LabelText(exercise.kind.label(app.language))
                        Text(exercise.title).font(Theme.panelTitle)
                        MarkdownText(text: exercise.summary, size: 13.5)
                    }
                    if !exercise.forbidden.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            LabelText(app.t("Without", "Sem usar"))
                            ForEach(exercise.forbidden, id: \.word) { rule in
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    Image(systemName: "nosign").foregroundStyle(Theme.fail).accessibilityHidden(true)
                                    Text(MarkdownText.attributed("`\(rule.word)`: \(rule.reason)", size: 13))
                                        .foregroundStyle(Theme.prose)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                    if !exercise.testCases.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            LabelText(app.t("The tests check", "Os testes conferem"))
                            ForEach(exercise.testCases, id: \.function) { test in
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    Text("•").foregroundStyle(Theme.tertiary).accessibilityHidden(true)
                                    Text(test.title).font(.callout).foregroundStyle(Theme.prose)
                                }
                            }
                        }
                    }
                    if !exercise.hints.isEmpty { hints }
                    if let chapter = app.course.chapter(id: exercise.chapter) {
                        VStack(alignment: .leading, spacing: 8) {
                            LabelText(app.t("From the chapter", "Do capítulo"))
                            Button { app.route = .chapter(chapter.id) } label: {
                                Label("\(chapter.number). \(chapter.title)", systemImage: "book")
                            }
                            .buttonStyle(.link)
                        }
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollEdgeEffectStyle(.soft, for: .top)
            .onChange(of: session.progress.hintsShown) { _, shown in
                guard shown > 0 else { return }
                withAnimation(motion) { proxy.scrollTo(hintID(shown - 1), anchor: .bottom) }
            }
        }
    }

    private var hints: some View {
        let hints = session.exercise.hints
        let shown = min(session.progress.hintsShown, hints.count)
        return VStack(alignment: .leading, spacing: 8) {
            LabelText(app.t("Hints", "Dicas"))
            ForEach(0..<shown, id: \.self) { i in
                VStack(alignment: .leading, spacing: 4) {
                    LabelText(app.t("Hint \(i + 1)", "Dica \(i + 1)"), color: Theme.warn)
                    MarkdownText(text: hints[i], size: 13)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .card(radius: Theme.innerRadius, fill: Theme.warn.opacity(0.08))
                .id(hintID(i))
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }
            HStack(spacing: 10) {
                if shown < hints.count {
                    Button { withAnimation(motion) { session.showNextHint() } } label: {
                        Label(shown == 0 ? app.t("Show a Hint", "Mostrar uma dica") : app.t("Another Hint", "Mais uma dica"), systemImage: "lightbulb")
                    }
                    Text(app.t("\(shown + 1) of \(hints.count)", "\(shown + 1) de \(hints.count)")).font(.subheadline).foregroundStyle(Theme.secondary)
                } else if session.exercise.kind != .predict {
                    Button { session.requestSolution() } label: { Label(app.t("See the Solution", "Ver a solução"), systemImage: "eye") }
                }
                Spacer()
                if shown > 0 {
                    Button(app.t("Hide Hints", "Esconder as dicas")) { withAnimation(motion) { session.hideHints() } }
                        .buttonStyle(.link)
                        .font(.callout)
                }
            }
            .controlSize(.small)
        }
    }

    private var motion: Animation? { reduceMotion ? nil : .smooth }

    private func hintID(_ index: Int) -> String { "hint-\(index)" }
}
