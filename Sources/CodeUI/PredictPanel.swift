import LearnCore
import LearnUI
import SwiftUI
import CodeCore

/// Embaixo do programa num exercício de previsão: as respostas possíveis e, depois de
/// responder, o veredito, a explicação e o que o programa fez de verdade.
struct PredictPanel: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Bindable var session: ExerciseSession
    let onReveal: (Int) -> Void

    private var prediction: Exercise.Prediction { session.exercise.prediction! }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if session.answered != nil { verdict }
                VStack(alignment: .leading, spacing: 8) {
                    Text(app.spec.predictQuestion(app.language))
                        .font(Theme.scaled(14, scale: scale, maxFactor: 1.5, weight: .semibold))
                        .foregroundStyle(Theme.text)
                    ForEach(prediction.options) { option in
                        OptionRow(option: option, state: state(of: option)) {
                            if session.answered == nil { session.choice = option.id }
                        }
                    }
                }
                if session.answered == nil {
                    HStack(spacing: 8) {
                        Image(systemName: session.choice == nil ? "hand.tap" : "return")
                            .font(Theme.scaled(12, scale: scale, maxFactor: 1.35))
                            .foregroundStyle(session.choice == nil ? Theme.secondary : Theme.link)
                            .accessibilityHidden(true)
                        Text(session.choice == nil
                             ? app.t("Pick an answer above, then press Answer (⌘↩).",
                                     "Escolha uma resposta acima e use Responder (⌘↩).")
                             : app.spec.predictFirst(app.language) + " " + app.t("Press Answer (⌘↩) in the toolbar.",
                                                                                 "Use Responder (⌘↩) na barra."))
                            .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                            .foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 2)
                } else {
                    explanation
                    compiler
                }
            }
            .padding(20)
            .frame(maxWidth: 860, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .task(id: session.answered) {
            if session.answered != nil { session.reveal() }
        }
    }

    private func state(of option: Exercise.Prediction.Option) -> OptionRow.State {
        guard let answered = session.answered else { return session.choice == option.id ? .chosen : .idle }
        if option.id == prediction.answer { return .correct }
        return option.id == answered ? .wrong : .idle
    }

    private var verdict: some View {
        ResultRow(textWidth: 260) {
            HStack(spacing: 12) {
                Image(systemName: session.answeredRight ? "checkmark.seal.fill" : "xmark.circle.fill")
                    .font(.system(size: max(20 * min(scale, 1.35), 18)))
                    .foregroundStyle(session.answeredRight ? Theme.pass : Theme.fail)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(session.answeredRight ? app.t("Right.", "Acertou.") : app.t("Not this time.", "Não foi dessa vez."))
                        .font(Theme.scaled(14, scale: scale, maxFactor: 1.45, weight: .semibold))
                        .foregroundStyle(Theme.text)
                    if !session.answeredRight, let right = prediction.correctOption {
                        Text(MarkdownText.attributed(app.t("The answer is: ", "A resposta é: ") + right.label, size: max(13 * min(scale, 1.45), Theme.minimumSize)))
                            .foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        } actions: {
            Button(app.t("Answer Again", "Responder de novo")) { session.answerAgain() }
            if let next = session.nextReading {
                Button { app.route = .chapter(next.id) } label: { Label(app.t("Next Chapter", "Próximo capítulo"), systemImage: "book") }
                    .buttonStyle(.borderedProminent)
                    .help(app.t("Read \(next.title)", "Ler \(next.title)"))
            } else if let next = session.nextExercise {
                Button { session.showNext() } label: { Label(app.t("Next Exercise", "Próximo exercício"), systemImage: "arrow.right") }
                    .buttonStyle(.borderedProminent)
                    .help(app.t("Open \(next.title) (⌘])", "Abrir \(next.title) (⌘])"))
            }
        }
        .padding(12)
        .card(radius: Theme.innerRadius, fill: (session.answeredRight ? Theme.pass : Theme.fail).opacity(0.08))
        .accessibilityElement(children: .contain)
    }

    private var explanation: some View {
        VStack(alignment: .leading, spacing: 6) {
            LabelText(app.t("Why", "Por quê"))
            MarkdownText(text: prediction.explanation, size: 14)
        }
    }

    @ViewBuilder private var compiler: some View {
        VStack(alignment: .leading, spacing: 8) {
            LabelText(app.t("What \(app.spec.tool) did", "O que o \(app.spec.tool) fez"))
            if let outcome = session.revealed {
                RunOutput(outcome: outcome, fileName: session.exercise.fileName, onReveal: onReveal)
            } else if session.revealing {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text(app.spec.runningPill(app.language) + "…")
                        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                        .foregroundStyle(Theme.secondary)
                }
            } else if app.toolchainState.isMissing {
                Text(app.t("Without \(app.spec.name) installed, there is only the explanation. See the course Overview for how to install it.",
                           "Sem o \(app.spec.name) instalado, fica só a explicação. Veja na Visão geral do curso como instalar."))
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                    .foregroundStyle(Theme.secondary)
            }
        }
    }
}

/// Uma resposta possível. Antes de responder, marca a escolha; depois, a certa em verde e a
/// errada escolhida em vermelho. A revisão do dia usa a mesma.
struct OptionRow: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var hovering = false
    enum State { case idle, chosen, correct, wrong }

    let option: Exercise.Prediction.Option
    let state: State
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: symbol)
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(color)
                    .accessibilityHidden(true)
                Text(MarkdownText.attributed(option.label, size: max(14 * min(scale, 1.5), Theme.minimumSize)))
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .card(radius: Theme.innerRadius, fill: fill)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .motionSafeAnimation(.easeOut(duration: 0.14), value: hovering)
        .accessibilityAddTraits(state == .chosen ? .isSelected : [])
        .accessibilityValue(accessibilityValue)
    }

    private var symbol: String {
        switch state {
        case .idle: "circle"
        case .chosen: "largecircle.fill.circle"
        case .correct: "checkmark.circle.fill"
        case .wrong: "xmark.circle.fill"
        }
    }

    private var color: Color {
        switch state {
        case .idle: Theme.secondary
        case .chosen: Theme.link
        case .correct: Theme.pass
        case .wrong: Theme.fail
        }
    }

    private var fill: Color {
        switch state {
        case .idle: hovering ? Theme.selection : Theme.fill
        case .chosen: Theme.link.opacity(0.11)
        case .correct: Theme.pass.opacity(0.1)
        case .wrong: Theme.fail.opacity(0.1)
        }
    }

    private var accessibilityValue: String {
        switch state {
        case .idle, .chosen: ""
        case .correct: lang.t("right answer", "resposta certa")
        case .wrong: lang.t("your answer, wrong", "sua resposta, errada")
        }
    }
}
