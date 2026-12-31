import CodeCore
import LearnCore
import LearnUI
import SwiftUI

/// A programming course's predictions in the day's review, outside the course. The program doesn't
/// run here: the right answer was already checked against the tool in the package tests.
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

/// The program, the question, and the possible answers; after the choice, the right one and why.
private struct PredictionReviewCard: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let spec: CourseSpec
    let exercise: Exercise
    let choice: String?
    let choose: (String) -> Void
    @State private var cardWidth: CGFloat = 0

    private var prediction: Exercise.Prediction { exercise.prediction! }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            MarkdownText(text: exercise.summary, size: 15)
            // The program and the answers side by side when it fits whole in half of the card.
            let layout = programWidth <= (cardWidth - 20) / 2
                ? AnyLayout(HStackLayout(alignment: .top, spacing: 20)) : AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
            layout {
                program
                answers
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
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { cardWidth = $0 }
    }

    private var codeSize: CGFloat { max(13 * min(scale, 1.5), Theme.minimumSize) }

    private var programWidth: CGFloat {
        let longest = exercise.starter.split(separator: "\n").map(\.count).max() ?? 0
        return CGFloat(longest) * codeSize * 0.62 + 24
    }

    private var program: some View {
        OverflowHorizontalScroll {
            Text(CodePalette.attributed(exercise.starter.trimmingCharacters(in: .newlines), size: codeSize, language: spec.language))
                .lineSpacing(3)
                .fixedSize()
                .textSelection(.enabled)
                .padding(12)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous).strokeBorder(Theme.hairline))
    }

    private var answers: some View {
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
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func state(of option: Exercise.Prediction.Option) -> OptionRow.State {
        guard let choice else { return .idle }
        if option.id == prediction.answer { return .correct }
        return option.id == choice ? .wrong : .idle
    }
}
