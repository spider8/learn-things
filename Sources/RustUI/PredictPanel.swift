import LearnCore
import LearnUI
import SwiftUI
import RustCore

/// Embaixo do programa num exercício de previsão: as respostas possíveis e, depois de
/// responder, o veredito, a explicação e o que o rustc fez de verdade.
struct PredictPanel: View {
    @Environment(AppModel.self) private var app
    @Bindable var session: ExerciseSession
    let onReveal: (Int) -> Void

    private var prediction: Exercise.Prediction { session.exercise.prediction! }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if session.answered != nil { verdict }
                VStack(alignment: .leading, spacing: 8) {
                    Text(app.t("What happens when rustc compiles and runs this program?", "O que acontece quando o rustc compila e roda este programa?"))
                        .font(.headline)
                        .foregroundStyle(Theme.text)
                    ForEach(prediction.options) { option in
                        OptionRow(option: option, state: state(of: option)) {
                            if session.answered == nil { session.choice = option.id }
                        }
                    }
                }
                if session.answered == nil {
                    HStack {
                        Text(session.choice == nil ? app.t("Pick an answer.", "Escolha uma resposta.")
                             : app.t("Answer before you compile: the point is to predict.", "Responda antes de compilar: o ponto é prever."))
                            .font(.callout)
                            .foregroundStyle(Theme.secondary)
                        Spacer()
                        Button { session.answer() } label: {
                            HStack(spacing: 6) {
                                Text(app.t("Answer", "Responder"))
                                KeyHint(keys: "⌘↩")
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(session.choice == nil)
                    }
                } else {
                    explanation
                    compiler
                }
            }
            .padding(16)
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
        HStack(spacing: 12) {
            Image(systemName: session.answeredRight ? "checkmark.seal.fill" : "xmark.circle.fill")
                .font(.title2)
                .foregroundStyle(session.answeredRight ? Theme.pass : Theme.fail)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(session.answeredRight ? app.t("Right.", "Acertou.") : app.t("Not this time.", "Não foi dessa vez."))
                    .font(.headline)
                    .foregroundStyle(Theme.text)
                if !session.answeredRight, let right = prediction.correctOption {
                    Text(MarkdownText.attributed(app.t("The answer is: ", "A resposta é: ") + right.label, size: 13))
                        .foregroundStyle(Theme.secondary)
                }
            }
            Spacer()
            Button(app.t("Answer Again", "Responder de novo")) { session.answerAgain() }
            if let next = session.nextExercise {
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
            LabelText(app.t("What rustc did", "O que o rustc fez"))
            if let outcome = session.revealed {
                RunOutput(outcome: outcome, fileName: session.exercise.fileName, onReveal: onReveal)
            } else if session.revealing {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text(app.t("Compiling…", "Compilando…")).foregroundStyle(Theme.secondary)
                }
            } else if app.toolchainState == .missing {
                Text(app.t("Without Rust installed, there is only the explanation. See the course Overview for how to install it.",
                           "Sem o Rust instalado, fica só a explicação. Veja na Visão geral do curso como instalar."))
                    .font(.callout)
                    .foregroundStyle(Theme.secondary)
            }
        }
    }
}

/// Uma resposta possível. Antes de responder, marca a escolha; depois, a certa em verde e a
/// errada escolhida em vermelho.
private struct OptionRow: View {
    @Environment(\.appLanguage) private var lang
    enum State { case idle, chosen, correct, wrong }

    let option: Exercise.Prediction.Option
    let state: State
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: symbol)
                    .foregroundStyle(color)
                    .accessibilityHidden(true)
                Text(MarkdownText.attributed(option.label, size: 14))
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
        case .idle: Theme.tertiary
        case .chosen: Theme.link
        case .correct: Theme.pass
        case .wrong: Theme.fail
        }
    }

    private var fill: Color {
        switch state {
        case .idle: Theme.fill
        case .chosen: Theme.link.opacity(0.1)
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
