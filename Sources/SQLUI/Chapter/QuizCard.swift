import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// Pergunta de múltipla escolha. A escolha fica salva; depois dela a certa fica verde, a errada
/// vermelha e aparece a explicação.
struct QuizCard: View {
    @Environment(CourseModel.self) private var app
    let quiz: GuideQuiz
    /// "Responder de novo" esconde a resposta salva até a próxima escolha, que a substitui.
    @State private var retrying = false

    var body: some View {
        let lang = app.language
        let answer = retrying ? nil : app.progress.quizAnswer(quiz.id)
        let right = answer.map { quiz.isRight($0) }
        TitledCard {
            HStack(spacing: 10) {
                LabelText(quiz.label.isEmpty ? lang.t("Question", "Pergunta") : quiz.label, color: Theme.link)
                Spacer()
                if let right {
                    Pill(text: right ? lang.t("correct", "acertou") : lang.t("incorrect", "errou"), color: right ? Theme.pass : Theme.fail, symbol: right ? "checkmark" : "xmark")
                }
            }
        } content: {
            QuizBody(quiz: quiz, answer: answer, choose: choose) {
                Button { retrying = true } label: { Label(lang.t("Answer again", "Responder de novo"), systemImage: "arrow.counterclockwise") }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
            }
        }
    }

    private func choose(_ key: String) {
        app.progress.answerQuiz(quiz.id, key)
        app.study.record(quiz.isRight(key) ? .solved : .missed, quiz.id)
        retrying = false
    }
}

/// O enunciado, as alternativas e, depois da resposta, o porquê. A resposta vem de fora: do
/// progresso no capítulo, da revisão do dia fora do curso.
struct QuizBody<Footer: View>: View {
    @Environment(\.appLanguage) private var lang
    let quiz: GuideQuiz
    let answer: String?
    let choose: (String) -> Void
    @ViewBuilder let footer: Footer

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            GuideText(html: quiz.question, size: 15)
            VStack(spacing: 6) {
                ForEach(Array(quiz.options.enumerated()), id: \.element.key) { index, option in
                    let letter = GuideQuiz.letter(at: index)
                    if let answer {
                        QuizOptionResult(option: option, letter: letter, picked: option.key == answer)
                    } else {
                        QuizOptionButton(option: option, letter: letter) { choose(option.key) }
                    }
                }
            }
            if answer != nil {
                VStack(alignment: .leading, spacing: 8) {
                    if !quiz.why.isEmpty {
                        LabelText(lang.t("Why", "Por quê"))
                        GuideText(html: quiz.why, size: 15)
                    }
                    footer
                }
                .transition(.opacity)
            }
        }
        .motionSafeAnimation(.smooth, value: answer)
    }
}

private struct QuizOptionButton: View {
    @Environment(\.textScale) private var scale
    let option: GuideQuiz.Option
    let letter: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(letter)
                    .font(Theme.scaled(12, scale: scale, weight: .bold, design: .monospaced))
                    .foregroundStyle(Theme.secondary)
                    .frame(width: 14 * min(scale, 1.4))
                Text(quizInline(option.html, size: max(14 * scale, Theme.minimumSize)))
                    .foregroundStyle(Theme.prose)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(radius: Theme.innerRadius, fill: hovering ? Theme.selection : Theme.fill)
            .contentShape(RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

/// Alternativa depois da resposta: verde a certa, vermelha a escolhida errada, as outras apagadas.
private struct QuizOptionResult: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let option: GuideQuiz.Option
    let letter: String
    let picked: Bool

    var body: some View {
        let color: Color? = option.correct ? Theme.pass : (picked ? Theme.fail : nil)
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Group {
                if let color {
                    Image(systemName: option.correct ? "checkmark.circle.fill" : "xmark.circle.fill").foregroundStyle(color)
                } else {
                    Text(letter).foregroundStyle(Theme.secondary)
                }
            }
            .font(Theme.scaled(12, scale: scale, weight: .bold, design: .monospaced))
            .frame(width: 14 * min(scale, 1.4))
            Text(quizInline(option.html, size: max(14 * scale, Theme.minimumSize)))
                .foregroundStyle(color == nil ? Theme.secondary : Theme.prose)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if picked {
                Text(lang.t("your answer", "sua resposta"))
                    .font(Theme.scaled(11, scale: scale))
                    .foregroundStyle(Theme.secondary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background((color ?? .clear).opacity(0.1), in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
                .strokeBorder(color.map { $0.opacity(0.45) } ?? Theme.hairline)
        )
        .accessibilityElement(children: .combine)
        .accessibilityValue(option.correct ? lang.t("correct", "correta") : (picked ? lang.t("your answer, incorrect", "sua resposta, errada") : ""))
    }
}

/// O HTML curto das alternativas (negrito, código) numa linha de texto.
@MainActor private func quizInline(_ html: String, size: CGFloat) -> AttributedString {
    var out = AttributedString()
    for block in RichText.parse(html) {
        guard case .paragraph(let runs) = block else { continue }
        if !out.characters.isEmpty { out += AttributedString("\n") }
        out += RichTextView.attributed(runs, size: size, bold: Theme.richText.bold)
    }
    return out.characters.isEmpty ? AttributedString(RichText.plain(html)) : out
}
