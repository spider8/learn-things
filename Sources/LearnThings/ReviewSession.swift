import LearnCore
import Observation

/// Uma revisão do dia: a fila tirada quando ela começou e o que o aluno respondeu.
@MainActor
@Observable
final class ReviewSession {
    let day: StudyDay
    let items: [ReviewRef]
    private(set) var index = 0
    /// A resposta ao item à mostra, até passar ao próximo.
    private(set) var choice: String?
    private(set) var outcomes: [(ref: ReviewRef, outcome: ReviewOutcome)] = []
    /// Os que o aluno deixou para depois: continuam na revisão de hoje.
    private(set) var skipped = 0

    init(day: StudyDay, items: [ReviewRef]) {
        self.day = day
        self.items = items
    }

    var current: ReviewRef? { index < items.count ? items[index] : nil }
    var finished: Bool { index >= items.count }
    /// Os certos, com dicas ou não.
    var rightCount: Int { outcomes.count { $0.outcome != .wrong } }
    var missed: [ReviewRef] { outcomes.filter { $0.outcome == .wrong }.map(\.ref) }

    func answer(_ choice: String, _ outcome: ReviewOutcome) {
        self.choice = choice
        outcomes.append((current!, outcome))
    }

    func advance() {
        guard choice != nil else { return }
        index += 1
        choice = nil
    }

    func skip() {
        guard choice == nil, !finished else { return }
        skipped += 1
        index += 1
    }
}
