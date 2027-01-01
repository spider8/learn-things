import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// Multiple-choice question. The choice stays saved; after it the right one turns green, the wrong
/// one red and the explanation appears.
struct QuizCard: View {
    @Environment(CourseModel.self) private var app
    let quiz: GuideQuiz
    /// "Answer Again" hides the saved answer until the next choice, which replaces it.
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
                    .figureControls()
            }
        }
        .announcesResult(right.map { $0 ? lang.t("Right.", "Acertou.") : missed(lang) })
    }

    private func missed(_ lang: AppLanguage) -> String {
        let answer = quiz.options.first(where: \.correct).map { String(GuideText.line($0.html, size: 14).characters) } ?? ""
        return lang.t("Not this time. The answer is: ", "Não foi dessa vez. A resposta é: ") + answer
    }

    private func choose(_ key: String) {
        app.progress.answerQuiz(quiz.id, key)
        app.study.record(quiz.isRight(key) ? .solved : .missed, quiz.id)
        retrying = false
    }
}

/// The statement, the options and, after the answer, the reason why. The answer comes from outside:
/// from the chapter's progress, or from the day's review outside the course.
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
                Text(GuideText.line(option.html, size: max(14 * scale, Theme.minimumSize)))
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

/// Option after the answer: the right one green, the wrong one chosen red, the others dimmed.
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
                    Image(systemName: option.correct ? "checkmark.circle.fill" : "xmark.circle.fill").foregroundStyle(color).accessibilityHidden(true)
                } else {
                    Text(letter).foregroundStyle(Theme.secondary)
                }
            }
            .font(Theme.scaled(12, scale: scale, weight: .bold, design: .monospaced))
            .frame(width: 14 * min(scale, 1.4))
            Text(GuideText.line(option.html, size: max(14 * scale, Theme.minimumSize)))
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
