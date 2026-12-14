import ParsersCore
import LearnCore
import LearnUI
import SwiftUI

/// O painel da direita de um exercício: enunciado, gramática, o que devolver, teoria e dicas.
struct ExerciseInspector: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let session: ExerciseSession

    var body: some View {
        let ex = session.exercise
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                GuideText(html: ex.summary, size: 15)

                section(app.t("Grammar", "Gramática")) {
                    GrammarPanel(grammar: ex.grammar)
                }

                section(app.t("What parse returns", "O que parse devolve")) {
                    GuideText(html: ex.returns, size: 14)
                }

                section(app.t("Hints", "Dicas")) {
                    HintsView(session: session)
                }

                section(app.t("The idea", "A ideia")) {
                    GuideText(html: ex.theory, size: 15)
                }

                if let world = ex.world {
                    section(app.t("In the real world", "No mundo real")) {
                        GuideText(html: world, size: 14, color: Theme.secondary)
                    }
                }

                if !ex.links.isEmpty {
                    section(app.t("Further reading", "Para ler mais")) {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(ex.links, id: \.url) { link in
                                VStack(alignment: .leading, spacing: 2) {
                                    Link(link.title, destination: link.url).font(.system(size: 13 * scale, weight: .medium))
                                    Text(link.note).font(.system(size: 12 * scale)).foregroundStyle(Theme.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 22)
            .padding(.vertical, 20)
        }
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            LabelText(title, tracking: 1)
            content()
        }
    }
}

private struct HintsView: View {
    @Environment(CourseModel.self) private var app
    let session: ExerciseSession

    var body: some View {
        let hints = session.exercise.hints
        let shown = session.hintsShown
        VStack(alignment: .leading, spacing: 10) {
            ForEach(0..<shown, id: \.self) { i in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("\(i + 1)").font(Theme.label()).foregroundStyle(Theme.warn)
                    GuideText(html: hints[i], size: 14)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.warn.opacity(0.1), in: .rect(cornerRadius: Theme.insetRadius))
            }
            HStack {
                if shown < hints.count {
                    Button {
                        session.showNextHint()
                    } label: {
                        Label(
                            shown == 0 ? app.t("Show a hint", "Mostrar uma dica") : app.t("Another hint", "Mais uma dica"),
                            systemImage: "lightbulb"
                        )
                    }
                    Text(app.t("\(shown) of \(hints.count)", "\(shown) de \(hints.count)")).font(.system(size: 11)).foregroundStyle(Theme.tertiary)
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
