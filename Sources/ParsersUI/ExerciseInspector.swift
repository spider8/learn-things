import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// O painel da direita de um exercício: enunciado, gramática, o que devolver, teoria e dicas.
struct ExerciseInspector: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let session: ExerciseSession
    @State private var height: CGFloat = 0

    var body: some View {
        let ex = session.exercise
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            LabelText(app.t("Prompt", "Enunciado"), color: Catalog.exercisesColor)
                            Spacer()
                            LevelDots(level: ex.level)
                        }
                        Text(ex.title)
                            .font(Theme.panelTitle(scale))
                            .foregroundStyle(Theme.text)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    GuideText(html: ex.summary, size: 13.5, color: Theme.prose, design: .default)

                    section(app.t("Grammar", "Gramática")) {
                        GrammarPanel(grammar: ex.grammar)
                    }

                    section(app.t("What to return", "O que devolver")) {
                        GuideText(html: ex.returns, size: 13.5, color: Theme.prose, design: .default)
                        if !ex.examples.isEmpty { ExampleTable(examples: ex.examples) }
                    }

                    section(app.t("The idea", "A ideia")) {
                        GuideText(html: ex.theory, size: 13.5, color: Theme.prose, design: .default)
                    }

                    // Tabelas e funções que o código do aluno chama, mas que não estão no editor.
                    if let ready = ex.prelude {
                        section(app.t("Already written", "Já vem pronto")) { CodeBlock(code: ready) }
                    }

                    if let world = ex.world {
                        section(app.t("In the real world", "No mundo real")) {
                            GuideText(html: world, size: 13, color: Theme.secondary, design: .default)
                        }
                    }

                    if !ex.links.isEmpty {
                        section(app.t("Further reading", "Para ler mais")) {
                            VStack(alignment: .leading, spacing: 10) {
                                ForEach(ex.links, id: \.url) { link in
                                    VStack(alignment: .leading, spacing: 2) {
                                        Link(link.title, destination: link.url)
                                            .font(Theme.scaled(13, scale: scale, weight: .medium))
                                            .multilineTextAlignment(.leading)
                                        Text(link.note)
                                            .font(Theme.scaled(12, scale: scale))
                                            .foregroundStyle(Theme.secondary)
                                    }
                                }
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
            }
            .scrollEdgeEffectStyle(.hard, for: .top)

            if !ex.hints.isEmpty {
                Divider().overlay(Theme.hairline)
                HintsView(session: session, limit: max(190, height * 0.4))
                    .padding(.horizontal, 20)
                    .padding(.vertical, 14)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            LabelText(title)
            content()
        }
    }
}

private struct HintsView: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let session: ExerciseSession
    /// A altura que as dicas abertas podem ter antes de rolar.
    let limit: CGFloat
    @State private var contentHeight: CGFloat = 0

    var body: some View {
        let hints = session.exercise.hints
        let shown = session.hintsShown
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                LabelText(app.t("Hints", "Dicas"))
                Spacer()
                Text(app.t("\(shown) of \(hints.count)", "\(shown) de \(hints.count)"))
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.3))
                    .monospacedDigit()
                    .foregroundStyle(Theme.secondary)
            }
            if shown > 0 {
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(0..<shown, id: \.self) { i in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text("\(i + 1)")
                                    .font(Theme.label(10, scale: scale))
                                    .monospacedDigit()
                                    .foregroundStyle(Theme.warn)
                                GuideText(html: hints[i], size: 13, color: Theme.prose, design: .default)
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Theme.warn.opacity(0.1), in: .rect(cornerRadius: Theme.insetRadius))
                        }
                    }
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
                }
                .frame(maxHeight: min(contentHeight, limit))
                .scrollBounceBehavior(.basedOnSize)
            }
            HStack {
                if shown < hints.count {
                    Button {
                        session.showNextHint()
                    } label: {
                        Label(
                            shown == 0 ? app.t("Show a Hint", "Mostrar uma dica") : app.t("Another Hint", "Mais uma dica"),
                            systemImage: "lightbulb"
                        )
                    }
                }
                Spacer()
                if shown > 0 {
                    Button(app.t("Hide", "Esconder")) { session.hideHints() }.buttonStyle(.link)
                }
            }
            .controlSize(.small)
        }
    }
}
