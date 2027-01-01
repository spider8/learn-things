import Foundation
import LearnCore
import LearnUI
import Observation
import ParsersCore

/// The state of an open exercise: code, test results and the last "Try it".
@MainActor
@Observable
final class ExerciseSession {
    let exercise: Exercise
    private unowned let app: CourseModel
    @ObservationIgnored let completer: TypeScriptCompleter

    var code: String {
        didSet {
            guard code != oldValue else { return }
            if !restoring {
                if reviewing == nil { app.progress.update(exercise.id) { $0.code = code } } else { saveReview() }
            }
            if app.progress.autoRun, !restoring { scheduleRun() }
        }
    }

    /// Redoing the exercise in the day's review: the code starts from the starter one and doesn't
    /// touch the saved one. Until there is a result, it and the hints are kept apart, for whoever
    /// leaves and comes back to go on.
    private(set) var reviewing: ReviewRun?
    private var reviewHints = 0
    @ObservationIgnored private var restoring = false

    private(set) var results: [TestOutcome?]
    private(set) var compileError: CompileError?
    private(set) var running = false
    private(set) var finishedOnce = false
    /// An exercise just solved in this run (for the celebration).
    private(set) var justSolved = false
    /// The code of the last run and how many runs have started: an error's explanation holds only
    /// for the run that showed it.
    private(set) var testedCode: String?
    private(set) var runs = 0

    var tryInput: String {
        didSet { if reviewing == nil { app.progress.update(exercise.id) { $0.tryInput = tryInput } } }
    }
    /// The view shows the confirmation and the solution sheet; the request also comes from the Exercise menu.
    var confirmingSolution = false
    var confirmingReset = false
    var showingSolution = false

    private(set) var trace: TraceResult?
    private(set) var traceInput = ""
    private(set) var tracing = false

    private var suiteTask: Task<Void, Never>?
    private var debounce: Task<Void, Never>?
    private var traceTask: Task<Void, Never>?

    /// The learner wrote this item in the other language and not yet in this one.
    var keepsOtherCode: Bool { hasOtherCode && reviewing == nil && app.progress.progress(exercise.id).code == nil }
    @ObservationIgnored private let hasOtherCode: Bool

    init(exercise: Exercise, app: CourseModel) {
        hasOtherCode = app.progress.hasCodeInOtherLanguage(exercise.id)
        self.exercise = exercise
        self.app = app
        completer = exercise.completer(app.sources, language: app.language)
        let saved = app.progress.progress(exercise.id)
        code = saved.code ?? exercise.starter
        tryInput = saved.tryInput ?? exercise.sample
        results = Array(repeating: nil, count: exercise.tests.count)
    }

    var passedCount: Int { results.compactMap { $0 }.filter(\.passed).count }
    var failedCount: Int { results.compactMap { $0 }.filter { !$0.passed }.count }
    var allPassed: Bool { finishedOnce && compileError == nil && passedCount == exercise.tests.count }

    /// Stops everything that could still write to progress after it has been reset.
    func cancelPending() {
        suiteTask?.cancel()
        debounce?.cancel()
        traceTask?.cancel()
    }

    /// What the learner left halfway and isn't in the other language's progress.
    var isUnfinished: Bool { reviewing != nil || tryInput != exercise.sample }

    /// The same exercise in another language: the code is the one from there, and the rest goes on from here.
    func takeOver(from old: ExerciseSession) {
        if old.tryInput != old.exercise.sample { tryInput = old.tryInput }
        guard let run = old.reviewing else { return }
        beginReview(run)
        reviewHints = max(reviewHints, old.reviewHints)
    }

    func beginReview(_ run: ReviewRun) {
        let draft = app.progress.progress(exercise.id).review
        reviewing = run
        reviewHints = draft?.hintsShown ?? 0
        run.resume(draft)
        replace(with: draft?.code ?? exercise.starter)
    }

    /// Saves the review draft; with the result, deletes it.
    private func saveReview() {
        guard let run = reviewing else { return }
        app.progress.update(exercise.id) { $0.review = run.draft(code: code, hintsShown: reviewHints) }
    }

    /// Goes back to the saved code.
    func endReview() {
        guard let run = reviewing else { return }
        // Giving up is also a result.
        if run.outcome != nil { saveReview() }
        reviewing = nil
        replace(with: app.progress.progress(exercise.id).code ?? exercise.starter)
    }

    private func replace(with text: String) {
        cancelPending()
        restoring = true
        code = text
        restoring = false
        results = Array(repeating: nil, count: exercise.tests.count)
        compileError = nil
        running = false
        finishedOnce = false
        justSolved = false
        trace = nil
        tracing = false
        testedCode = nil
        runs += 1
    }

    /// What counts for the screens: the saved one, or that of the ongoing review.
    var progress: ExerciseProgress {
        guard let reviewing else { return app.progress.progress(exercise.id) }
        var shown = ExerciseProgress()
        shown.code = code
        shown.hintsShown = reviewHints
        shown.solved = reviewing.outcome == .right || reviewing.outcome == .hard
        shown.sawSolution = reviewing.outcome == .wrong
        return shown
    }
    var hintsShown: Int { progress.hintsShown }

    func showNextHint() {
        if let reviewing {
            reviewHints = min(exercise.hints.count, reviewHints + 1)
            reviewing.hintShown()
            return saveReview()
        }
        app.progress.update(exercise.id) { $0.hintsShown = min(exercise.hints.count, $0.hintsShown + 1) }
        app.study.record(.hint, exercise.id)
    }

    func hideHints() {
        if reviewing != nil {
            reviewHints = 0
            return saveReview()
        }
        app.progress.update(exercise.id) { $0.hintsShown = 0 }
    }

    /// Whoever already solved it or saw the solution opens it directly; the others confirm first.
    func requestSolution() {
        if progress.solved || progress.sawSolution { openSolution() } else { confirmingSolution = true }
    }

    func openSolution() {
        if let reviewing {
            reviewing.solutionOpened()
            saveReview()
        } else {
            app.progress.update(exercise.id) { $0.sawSolution = true }
            app.study.record(.solution, exercise.id)
        }
        showingSolution = true
    }

    func dismissSolvedBanner() { justSolved = false }

    var canReset: Bool { code != exercise.starter }

    func requestReset() {
        if canReset { confirmingReset = true }
    }

    func resetToStarter() { replaceCode(exercise.starter) }
    func loadSolution() { replaceCode(exercise.solution) }

    /// The verdict on screen was for the code that is gone.
    private func replaceCode(_ text: String) {
        guard text != code else { return }
        code = text
        replace(with: text)
        if app.progress.autoRun { scheduleRun() }
    }

    // MARK: Tests

    /// The tasks here don't retain the session (`weak`): it holds the app as `unowned`, and a run
    /// that outlived both would crash the process.
    private func scheduleRun() {
        debounce?.cancel()
        debounce = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(650))
            guard !Task.isCancelled, let self else { return }
            runTests(automatic: true)
        }
    }

    /// `automatic` is the run that editing triggers on its own: it doesn't close the explanation
    /// the learner is reading while fixing.
    func runTests(automatic: Bool = false) {
        debounce?.cancel()
        suiteTask?.cancel()
        let code = self.code
        let stream = app.runner.suite(code: code, exercise: exercise)
        results = Array(repeating: nil, count: exercise.tests.count)
        // In the edit-triggered run, the error stays until the first result: removing it and
        // putting it back would send whoever is reading its explanation to the top.
        if !automatic { compileError = nil }
        running = true
        justSolved = false
        testedCode = code
        if !automatic { runs += 1 }
        // The Try it on screen is for code that no longer exists: redo it with the same input.
        if trace != nil { startTrace(traceInput) }
        suiteTask = Task { [weak self] in
            for await event in stream {
                guard !Task.isCancelled, let self else { return }
                switch event {
                case .compileFailed(let e): compileError = e
                case .test(let t):
                    compileError = nil
                    results[t.index] = t
                case .finished: finish()
                }
            }
        }
    }

    private func finish() {
        running = false
        finishedOnce = true
        let all = allPassed
        if let reviewing {
            if all {
                reviewing.passed()
                saveReview()
            }
            return
        }
        let was = progress.solved
        app.progress.update(exercise.id) {
            $0.solved = $0.solved || all
            $0.passed = compileError == nil ? passedCount : 0
            $0.total = exercise.tests.count
        }
        if all { app.study.record(.solved, exercise.id) }
        justSolved = all && !was
    }

    /// The last run's result in one sentence, for VoiceOver.
    var resultText: String? {
        guard finishedOnce, !running else { return nil }
        if let compileError {
            let place = compileError.line.map { app.t("Error on line \($0): ", "Erro na linha \($0): ") } ?? app.t("Error: ", "Erro: ")
            return place + compileError.message
        }
        return app.language.testsResult(passedCount, of: exercise.tests.count)
    }

    /// The prefix of the keys of this run's explanations.
    var explainScope: String { "parsers/\(exercise.id)#\(runs)" }

    func compileReport(_ error: CompileError) -> ErrorReport {
        .parsers(error, exercise: exercise, code: testedCode ?? code, language: app.language)
    }

    func testReport(_ outcome: TestOutcome) -> ErrorReport {
        .parsers(outcome, test: exercise.tests[outcome.index], exercise: exercise, code: testedCode ?? code,
                 ruleLine: ruleLine(outcome.error?.rule), language: app.language)
    }

    /// Editor marks: the compile error or the first exception that points to a line.
    var marks: [LineMark] {
        if let e = compileError, let line = e.line { return [LineMark(line: line, message: e.message)] }
        for r in results.compactMap({ $0 }) {
            guard let err = r.error, err.kind != "parse" else { continue }
            if let line = err.line ?? ruleLine(err.rule) { return [LineMark(line: line, message: err.message)] }
        }
        if let e = trace?.compileError, let line = e.line { return [LineMark(line: line, message: e.message)] }
        return []
    }

    /// The line where function `name` is declared in the current code.
    func ruleLine(_ name: String?) -> Int? {
        guard let name else { return nil }
        var line = 1
        for raw in code.split(separator: "\n", omittingEmptySubsequences: false) {
            let t = raw.drop { $0 == " " }
            if t.hasPrefix("function \(name)(") || t.hasPrefix("function \(name) (") || t.hasPrefix("function \(name)<") {
                return line
            }
            line += 1
        }
        return nil
    }

    // MARK: Try it

    func runTrace(input: String? = nil) {
        if let input { tryInput = input }
        startTrace(tryInput)
    }

    private func startTrace(_ text: String) {
        traceTask?.cancel()
        let code = self.code
        tracing = true
        let runner = app.runner
        let exercise = self.exercise
        traceTask = Task { [weak self] in
            let result = await runner.trace(code: code, exercise: exercise, input: text)
            guard !Task.isCancelled, let self else { return }
            trace = result
            traceInput = text
            tracing = false
        }
    }
}
