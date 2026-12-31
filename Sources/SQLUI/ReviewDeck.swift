import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The guide's questions in the daily review, outside the course: they don't need the database.
@MainActor
final class SQLReviewDeck: ReviewDeck {
    private let quizzes: [String: GuideQuiz]

    init?(language: AppLanguage) {
        guard let guide = try? Guide.load(from: ResourceLocator.content(language)) else { return nil }
        quizzes = Dictionary(uniqueKeysWithValues: guide.chapters.flatMap(\.quizzes).map { ($0.id, $0) })
    }

    func options(item: String) -> [String] { quizzes[item]?.options.map(\.key) ?? [] }

    func isRight(item: String, choice: String) -> Bool { quizzes[item]?.isRight(choice) ?? false }

    func card(item: String, choice: String?, choose: @escaping (String) -> Void) -> AnyView? {
        guard let quiz = quizzes[item] else { return nil }
        return AnyView(QuizBody(quiz: quiz, answer: choice, choose: choose) { EmptyView() })
    }
}
