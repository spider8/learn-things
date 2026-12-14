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
        let right = answer.map { key in quiz.options.contains { $0.key == key && $0.correct } }
        TitledCard {
            HStack(spacing: 10) {
                LabelText(quiz.label.isEmpty ? lang.t("Question", "Pergunta") : quiz.label, color: Theme.link)
                Spacer()
                if let right {
                    Pill(text: right ? lang.t("correct", "acertou") : lang.t("incorrect", "errou"), color: right ? Theme.pass : Theme.fail, symbol: right ? "checkmark" : "xmark")
                }
            }
        } content: {
            VStack(alignment: .leading, spacing: 14) {
                GuideText(html: quiz.question, size: 15)
                VStack(spacing: 6) {
                    ForEach(quiz.options, id: \.key) { option in
                        if let answer {
                            QuizOptionResult(option: option, picked: option.key == answer)
                        } else {
                            Button { choose(option) } label: { QuizOptionLabel(option: option) }
                                .buttonStyle(.glass)
                                .buttonBorderShape(.roundedRectangle(radius: Theme.innerRadius))
                        }
                    }
                }
                if answer != nil {
                    VStack(alignment: .leading, spacing: 8) {
                        if !quiz.why.isEmpty {
                            LabelText(lang.t("Why", "Por quê"))
                            GuideText(html: quiz.why, size: 15)
                        }
                        Button { retrying = true } label: { Label(lang.t("Answer again", "Responder de novo"), systemImage: "arrow.counterclockwise") }
                            .buttonStyle(.glass)
                            .controlSize(.small)
                    }
                    .transition(.opacity)
                }
            }
        }
        .animation(.smooth, value: answer)
    }

    private func choose(_ option: GuideQuiz.Option) {
        app.progress.answerQuiz(quiz.id, option.key)
        retrying = false
    }
}

private struct QuizOptionLabel: View {
    @Environment(\.textScale) private var scale
    let option: GuideQuiz.Option

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(option.key)
                .font(.system(size: 12 * scale, weight: .bold, design: .monospaced))
                .foregroundStyle(Theme.secondary)
                .frame(width: 14 * scale)
            Text(quizInline(option.html, size: 14 * scale))
                .foregroundStyle(Theme.prose)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 4)
        .padding(.horizontal, 2)
        .contentShape(.rect)
    }
}

/// Alternativa depois da resposta: verde a certa, vermelha a escolhida errada, as outras apagadas.
private struct QuizOptionResult: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let option: GuideQuiz.Option
    let picked: Bool

    var body: some View {
        let color: Color? = option.correct ? Theme.pass : (picked ? Theme.fail : nil)
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Group {
                if let color {
                    Image(systemName: option.correct ? "checkmark.circle.fill" : "xmark.circle.fill").foregroundStyle(color)
                } else {
                    Text(option.key).foregroundStyle(Theme.secondary)
                }
            }
            .font(.system(size: 12 * scale, weight: .bold, design: .monospaced))
            .frame(width: 14 * scale)
            Text(quizInline(option.html, size: 14 * scale))
                .foregroundStyle(color == nil ? Theme.secondary : Theme.prose)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if picked {
                Text(lang.t("your answer", "sua resposta")).font(.system(size: 11)).foregroundStyle(Theme.secondary)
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
