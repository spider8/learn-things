import EditorCore
import LearnCore
import LearnUI
import PieceUI
import SwiftUI

/// The final challenge, above the editor: the step's question, the three answers and, after
/// choosing, the reason. The step's keys go to the page when the learner answers, and the editor
/// shows what they did.
struct ChallengeCard: View {
    @Environment(PocketLab.self) private var lab
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        if let challenge = lab.challenge, let run = lab.challengeRun {
            VStack(alignment: .leading, spacing: 10) {
                header(challenge, run)
                if run.step < challenge.steps.count {
                    question(challenge.steps[run.step], run)
                } else {
                    finished(challenge, run)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(radius: Theme.innerRadius, fill: Theme.fill)
            .announcesResult(spoken(challenge, run))
        }
    }

    /// The reason after each answer, and the score at the end.
    private func spoken(_ challenge: Challenge, _ run: PocketLab.ChallengeRun) -> String? {
        guard run.step < challenge.steps.count else { return score(run) }
        return run.picked.map { reason(challenge.steps[run.step], picked: $0) }
    }

    private func reason(_ step: Challenge.Step, picked: Int) -> String {
        (picked == step.answer ? lang.t("Right. ", "Isso. ") : lang.t("Not quite. ", "Não é essa. ")) + step.why
    }

    private func score(_ run: PocketLab.ChallengeRun) -> String {
        run.right == run.answered
            ? lang.t("All \(run.right) right. The editor you built answers like Vim.",
                     "Acertou as \(run.right). O editor que você montou responde como o Vim.")
            : lang.t("\(run.right) of \(run.answered) right. Run it again and watch the editor at each step.",
                     "\(run.right) de \(run.answered) certas. Faça de novo e olhe o editor a cada passo.")
    }

    private func header(_ challenge: Challenge, _ run: PocketLab.ChallengeRun) -> some View {
        HStack(spacing: 8) {
            LabelText(run.step < challenge.steps.count
                      ? lang.t("Final challenge · step \(run.step + 1) of \(challenge.steps.count)",
                               "Desafio final · passo \(run.step + 1) de \(challenge.steps.count)")
                      : lang.t("Final challenge", "Desafio final"))
            Spacer()
            Button { lab.endChallenge() } label: {
                Image(systemName: "xmark")
            }
            .buttonStyle(.borderless)
            .help(lang.t("End the challenge and go back to your text", "Sair do desafio e voltar ao seu texto"))
            .accessibilityLabel(lang.t("End Challenge", "Sair do desafio"))
        }
    }

    @ViewBuilder private func question(_ step: Challenge.Step, _ run: PocketLab.ChallengeRun) -> some View {
        Text(questionText(step))
            .font(Theme.scaled(14, scale: scale, maxFactor: 1.45, weight: .semibold))
            .foregroundStyle(Theme.text)
            .fixedSize(horizontal: false, vertical: true)
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { choices(step, run) }
            VStack(alignment: .leading, spacing: 6) { choices(step, run) }
        }
        if step.choices.contains(where: { $0.hasSuffix(" ") }) {
            Text(lang.t("· marks a space at the end of the line.", "· marca um espaço no fim da linha."))
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.secondary)
                .accessibilityHidden(true)
        }
        if let picked = run.picked {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(reason(step, picked: picked))
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.45))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Button { lab.nextStep() } label: {
                    Label(lang.t("Next", "Próximo"), systemImage: "arrow.right")
                }
                .keyboardShortcut(.defaultAction)
            }
        } else {
            Text(step.keys.isEmpty
                 ? lang.t("No new key: the text is the one on the screen.", "Nenhuma tecla nova: o texto é o que está na tela.")
                 : lang.t("Answer first: the keys go to the editor when you choose.",
                          "Responda antes: as teclas vão para o editor quando você escolhe."))
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.tertiary)
        }
    }

    /// "Depois de 2wcwazul<Esc>, o que diz a linha 1?", with the keys in a monospaced font.
    private func questionText(_ step: Challenge.Step) -> AttributedString {
        if step.asks == .pieces {
            return AttributedString(lang.t("And in how many pieces does the piece table hold the whole text now?", "E em quantos pedaços a piece table guarda o texto inteiro agora?"))
        }
        var keys = AttributedString(step.keys)
        keys.font = mono(14, weight: .semibold)
        return AttributedString(lang.t("After ", "Depois de ")) + keys
            + AttributedString(lang.t(", what does line \(step.row) read?", ", o que diz a linha \(step.row)?"))
    }

    @ViewBuilder private func choices(_ step: Challenge.Step, _ run: PocketLab.ChallengeRun) -> some View {
        ForEach(step.choices.indices, id: \.self) { index in
            ChoiceButton(text: step.choices[index], state: state(of: index, step, run)) { lab.pick(index) }
                .disabled(run.picked != nil)
        }
    }

    private func state(of index: Int, _ step: Challenge.Step, _ run: PocketLab.ChallengeRun) -> ChoiceButton.State {
        guard let picked = run.picked else { return .idle }
        if index == step.answer { return .right }
        return index == picked ? .wrong : .idle
    }

    private func finished(_ challenge: Challenge, _ run: PocketLab.ChallengeRun) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(score(run))
                .font(Theme.scaled(14, scale: scale, maxFactor: 1.45, weight: .semibold))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button(lang.t("Again", "De novo")) { lab.startChallenge() }
                Button(lang.t("Back to My Text", "Voltar ao meu texto")) { lab.endChallenge() }
                    .keyboardShortcut(.defaultAction)
            }
        }
    }

    private func mono(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        Theme.scaled(size, scale: scale, maxFactor: 1.45, weight: weight, design: .monospaced)
    }
}

/// A challenge answer: the line's text, in a monospaced font, and after choosing whether it was the
/// right one.
private struct ChoiceButton: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var hovering = false
    enum State { case idle, right, wrong }

    let text: String
    let state: State
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(color)
                    .accessibilityHidden(true)
                Text(visible(text))
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.45, design: .monospaced))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                    .fixedSize()
                    .accessibilityLabel(spokenLine(text, lang))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .contentShape(Rectangle())
            .card(radius: Theme.innerRadius, fill: fill)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .motionSafeAnimation(.easeOut(duration: 0.14), value: hovering)
        .accessibilityValue(state == .right ? lang.t("right answer", "resposta certa")
                            : state == .wrong ? lang.t("your answer, wrong", "sua resposta, errada") : "")
    }

    private var symbol: String {
        switch state {
        case .idle: "circle"
        case .right: "checkmark.circle.fill"
        case .wrong: "xmark.circle.fill"
        }
    }

    private var color: Color {
        switch state {
        case .idle: Theme.secondary
        case .right: Theme.pass
        case .wrong: Theme.fail
        }
    }

    private var fill: Color {
        switch state {
        case .idle: hovering ? Theme.selection : Theme.panel
        case .right: Theme.pass.opacity(0.12)
        case .wrong: Theme.fail.opacity(0.12)
        }
    }
}
