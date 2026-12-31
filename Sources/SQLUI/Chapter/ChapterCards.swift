import SQLCore
import LearnCore
import LearnUI
import Observation

/// What a chapter's cards have already shown. The page's stack is lazy and remakes a card that
/// scrolls out of view: kept here, the verdict is still there when the learner scrolls back.
@MainActor
@Observable
final class ChapterCards {
    @ObservationIgnored private var attempts: [String: GuideAttempt] = [:]
    @ObservationIgnored private var examples: [String: ExampleRun] = [:]

    func attempt(_ id: String) -> GuideAttempt {
        if let kept = attempts[id] { return kept }
        let new = GuideAttempt()
        attempts[id] = new
        return new
    }

    func example(_ id: String) -> ExampleRun {
        if let kept = examples[id] { return kept }
        let new = ExampleRun()
        examples[id] = new
        return new
    }

    /// Entering or leaving the day's review starts the card over, without the solution open, even
    /// when out of view.
    func restart(_ id: String) {
        attempts[id]?.clear()
        attempts[id]?.showSolution = false
    }

    /// The store database was restored: the examples' results came from what no longer exists.
    func forgetExamples() {
        for example in examples.values { example.output = nil }
    }
}

/// The last run or check of a guide exercise.
@MainActor
@Observable
final class GuideAttempt {
    enum Busy { case running, checking }

    var output: ScriptRun?
    var verdict: GuideVerdict?
    /// How many times the learner has checked.
    var count = 0
    /// The code of the last check, which is what Explain sends to the model.
    var checkedCode: String?
    var failure: PGError?
    var busy: Busy?
    var ticket: QueryTicket?
    var marks: [LineMark] = []
    var showSolution = false

    func clear() {
        output = nil
        verdict = nil
        failure = nil
        marks = []
    }
}

/// The last run of a chapter example.
@MainActor
@Observable
final class ExampleRun {
    enum Output {
        case run(ScriptRun, source: String)
        case plan(ScriptRun, source: String)
        case failure(PGError)
    }

    var output: Output?
    var running = false
    var ticket: QueryTicket?
}
