import CodeCore
import LearnCore
import LearnUI
import SwiftUI

/// As previsões de um curso de programação na revisão do dia, fora do curso. O programa não
/// roda aqui: a resposta certa já foi conferida nos testes do pacote contra a ferramenta.
@MainActor
final class PredictionDeck: ReviewDeck {
    private let spec: CourseSpec
    private let predictions: [String: Exercise]

    init?(spec: CourseSpec, language: AppLanguage) {
        guard let course = try? spec.language.loadCourse(language) else { return nil }
        self.spec = spec
        predictions = Dictionary(uniqueKeysWithValues: course.exercises.filter { $0.prediction != nil }.map { ($0.id, $0) })
    }

    func options(item: String) -> [String] { predictions[item]?.prediction?.options.map(\.id) ?? [] }

    func isRight(item: String, choice: String) -> Bool { predictions[item]?.prediction?.answer == choice }

    func card(item: String, choice: String?, choose: @escaping (String) -> Void) -> AnyView? {
        guard let exercise = predictions[item] else { return nil }
        return AnyView(PredictionReviewCard(spec: spec, exercise: exercise, choice: choice, choose: choose)
            .environment(\.codeLanguage, spec.language))
    }
}

/// O programa, a pergunta e as respostas possíveis; depois da escolha, a certa e o porquê.
private struct PredictionReviewCard: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let spec: CourseSpec
    let exercise: Exercise
    let choice: String?
    let choose: (String) -> Void

    private var prediction: Exercise.Prediction { exercise.prediction! }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            MarkdownText(text: exercise.summary, size: 15)
            OverflowHorizontalScroll {
                Text(CodePalette.attributed(exercise.starter.trimmingCharacters(in: .newlines), size: max(13 * min(scale, 1.5), Theme.minimumSize), language: spec.language))
                    .lineSpacing(3)
                    .fixedSize()
                    .textSelection(.enabled)
                    .padding(12)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous).strokeBorder(Theme.hairline))
            VStack(alignment: .leading, spacing: 8) {
                Text(spec.predictQuestion(lang))
                    .font(Theme.scaled(14, scale: scale, maxFactor: 1.5, weight: .semibold))
                    .foregroundStyle(Theme.text)
                ForEach(prediction.options) { option in
                    OptionRow(option: option, state: state(of: option)) {
                        if choice == nil { choose(option.id) }
                    }
                }
            }
            if choice != nil {
                VStack(alignment: .leading, spacing: 6) {
                    LabelText(lang.t("Why", "Por quê"))
                    MarkdownText(text: prediction.explanation, size: 14)
                }
                .transition(.opacity)
            }
        }
        .motionSafeAnimation(.smooth, value: choice)
    }

    private func state(of option: Exercise.Prediction.Option) -> OptionRow.State {
        guard let choice else { return .idle }
        if option.id == prediction.answer { return .correct }
        return option.id == choice ? .wrong : .idle
    }
}
