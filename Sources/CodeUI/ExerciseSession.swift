import Foundation
import LearnCore
import LearnUI
import Observation
import CodeCore

/// An open exercise: the code, the last test run, and what is selected in it.
@MainActor
@Observable
final class ExerciseSession {
    let exercise: Exercise
    @ObservationIgnored unowned let app: CourseModel

    var code: String {
        didSet {
            guard code != oldValue else { return }
            if !restoring {
                if reviewing == nil { app.progress.update(exercise.id) { $0.code = code } } else { saveReview() }
            }
            scheduleAutoRun()
        }
    }

    /// Redoing the exercise in the day's review: the code starts from the starter one and doesn't
    /// touch the saved one. Until there is a result, it and the hints are kept apart, for whoever
    /// leaves and comes back to go on.
    private(set) var reviewing: ReviewRun?
    private var reviewHints = 0
    @ObservationIgnored private var restoring = false

    /// The result of each test of the last run, in the order of `exercise.tests`.
    private(set) var results: [TestResult] = []
    /// The compiler warnings in a run that compiled.
    private(set) var warnings: [Diagnostic] = []
    /// The errors and warnings of a run that didn't compile (or whose syntax `bash -n` refused).
    private(set) var compileErrors: [Diagnostic]?
    /// The forbidden words the code used, in a run refused before compiling.
    private(set) var violations: [Exercise.Violation]?
    /// The learner asked for the tests with a blank file: there is nothing to compile, and the
    /// errors would only talk about the test file.
    private(set) var emptyFile = false
    /// A failure of the app, not of the learner's code.
    private(set) var failure: String?
    private(set) var running = false
    private(set) var finishedOnce = false
    /// The last run's code, so that the editor marks only hold while it doesn't change.
    private(set) var testedCode: String?
    /// The runs the learner asked for (and the code swaps): an error's explanation only holds for
    /// the run that showed it.
    private(set) var runs = 0

    /// What the bottom panel shows: a test, or the compiler warnings.
    var selection: TestSelection?

    enum TestSelection: Hashable {
        case test(Int)
        case warnings
    }

    @ObservationIgnored private var runTask: Task<Void, Never>?
    @ObservationIgnored private var autoRun: Task<Void, Never>?

    /// The learner wrote this item in the other language and not yet in this one.
    var keepsOtherCode: Bool { hasOtherCode && reviewing == nil && progress.code == nil }
    @ObservationIgnored private let hasOtherCode: Bool

    init(exercise: Exercise, app: CourseModel) {
        hasOtherCode = app.progress.hasCodeInOtherLanguage(exercise.id)
        self.exercise = exercise
        self.app = app
        code = app.progress.progress(exercise.id).code ?? exercise.starter
        choice = app.progress.progress(exercise.id).prediction
    }

    /// Stops everything that could still write to progress after it has been reset.
    func cancelPending() {
        runTask?.cancel()
        autoRun?.cancel()
    }

    /// What the learner left halfway and isn't in the other language's progress.
    var isUnfinished: Bool { reviewing != nil || choice != nil && answered == nil }

    /// The same exercise in another language: the code is the one from there, and the rest goes on from here.
    func takeOver(from old: ExerciseSession) {
        if answered == nil { choice = old.choice }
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
        clearRun()
        restoring = true
        code = text
        restoring = false
    }

    /// Forgets the last run, which was of other code.
    private func clearRun() {
        cancelPending()
        running = false
        finishedOnce = false
        testedCode = nil
        results = []
        warnings = []
        compileErrors = nil
        violations = nil
        emptyFile = false
        failure = nil
        selection = nil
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
    var total: Int { exercise.tests.count }
    var passedCount: Int { results.filter(\.passed).count }
    var compiles: Bool { compileErrors == nil }
    var allPassed: Bool {
        finishedOnce && !running && compiles && violations == nil && failure == nil && total > 0 && passedCount == total
    }

    func result(_ index: Int) -> TestResult? {
        results.indices.contains(index) ? results[index] : nil
    }

    /// The recorded result, while this session hasn't run anything (the app just opened, or the
    /// language went and came back): the header and the panel say the same.
    var savedRun: (passed: Int, total: Int)? {
        guard !finishedOnce, canReset, progress.total > 0 else { return nil }
        return (progress.passed, progress.total)
    }

    /// The last run's result in one sentence, for the panel and for VoiceOver. A rule's words come
    /// in backticks.
    var resultText: String? {
        guard finishedOnce, !running else { return nil }
        let t = app.t
        if emptyFile { return t("The file is empty.", "O arquivo está vazio.") }
        if let errors = compileErrors { return app.spec.summary(ofRejected: errors)(app.language) }
        if let violations {
            func words(_ list: [Exercise.Violation]) -> String {
                app.language.list(Set(list.map(\.word)).sorted().map(\.ruleMarkdown))
            }
            let used = violations.filter { $0.line != nil }
            return used.isEmpty
                ? t("The tests pass, but the code is missing \(words(violations)), which this exercise requires.",
                    "Os testes passam, mas falta \(words(violations)) no código, que este exercício exige.")
                : t("The code uses \(words(used)), which this exercise forbids.", "O código usa \(words(used)), que este exercício proíbe.")
        }
        if failure != nil { return t("The tests did not run.", "Os testes não rodaram.") }
        return app.language.testsResult(passedCount, of: total)
    }

    // MARK: Navigation

    /// The exercise is from an in-depth guide, not from a course chapter.
    var fromGuide: Bool { app.course.chapter(id: exercise.chapter)?.part == .guide }

    var nextExercise: Exercise? { app.course.next(after: exercise) }
    /// An exercise still left, for whoever reached the last one and left some behind.
    var pendingExercise: Exercise? { app.course.exercises.first { $0 != exercise && !app.progress.progress($0.id).solved } }

    func showNext() { nextExercise.map { app.route = .exercise($0.id) } }
    func showChapter() { app.route = .chapter(exercise.chapter) }

    /// The next chapter, when this exercise closes its own and the reading there hasn't been done
    /// yet: the step after getting it right is to read it, not the first exercise of a subject not
    /// yet seen.
    var nextReading: Chapter? {
        guard let chapter = app.course.chapter(id: exercise.chapter), chapter.exercises.last == exercise,
              let next = app.nextChapter(after: chapter), !app.progress.isRead(next.id) else { return nil }
        return next
    }

    /// Under "All tests passed".
    var successText: String {
        let solved = app.solvedCount
        guard let reading = nextReading, solved < app.course.exercises.count else {
            return app.course.successMessage(after: exercise, solvedCount: solved)
        }
        return app.t("Next, the reading: \(reading.title)", "Agora, a leitura: \(reading.title)")
    }

    /// What the header says about the code in the editor. `solved`, in progress, means some code
    /// has already passed: restored, edited, or swapped, the current one still needs testing.
    enum CodeState { case solved, solvedBefore, tested, untested }

    var codeState: CodeState {
        if allPassed { return .solved }
        if finishedOnce, failure == nil { return .tested }
        return progress.solved ? .solvedBefore : .untested
    }

    var canReset: Bool { code != exercise.starter }
    var confirmingReset = false

    func requestReset() {
        if canReset { confirmingReset = true }
    }

    // MARK: Playground

    /// The code runs on its own: in the Playground one can see what it prints.
    var opensInPlayground: Bool { exercise.kind != .predict && app.spec.isProgram(code) }
    var confirmingPlayground = false

    /// Takes a copy of the code to the Playground; before replacing what the learner wrote there, it asks.
    func requestPlayground() {
        if app.playground.holdsOnlyAnExample { openPlayground() } else { confirmingPlayground = true }
    }

    func openPlayground() { app.playground.open(code) }

    // MARK: Hints and solution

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

    var showingSolution = false
    var confirmingSolution = false

    /// Opens the solution; before solving (and the first time), it asks.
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

    func resetToStarter() { replaceCode(exercise.starter) }
    func loadSolution() { replaceCode(exercise.solution) }

    private func replaceCode(_ text: String) {
        clearRun()
        code = text
    }

    // MARK: Tests

    /// After a run that compiled and passed something, editing tests again on its own, unhurriedly,
    /// so as not to compile on every keystroke.
    ///
    /// The tasks here don't retain the session (`weak`): it keeps the app as `unowned`, and a run
    /// that outlived both would crash the process.
    private func scheduleAutoRun() {
        autoRun?.cancel()
        guard finishedOnce, compiles, passedCount > 0 else { return }
        autoRun = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(1500))
            guard !Task.isCancelled, let self else { return }
            runTests(automatic: true)
        }
    }

    /// `automatic` is the run that editing triggers on its own: it doesn't close the explanation
    /// the learner is reading while fixing.
    func runTests(automatic: Bool = false) {
        if exercise.kind == .predict { return answer() }
        autoRun?.cancel()
        guard let runner = app.runner else { return }
        let code = self.code
        if running, code == testedCode { return }
        runTask?.cancel()
        if code.allSatisfy(\.isWhitespace) {
            clearRun()
            testedCode = code
            finishedOnce = true
            emptyFile = true
            return
        }
        running = true
        testedCode = code
        if !automatic { runs += 1 }
        let exercise = self.exercise
        let course = app.course
        runTask = Task { [weak self, exercise] in
            let outcome = await runner.test(exercise, code: code, course: course)
            guard !Task.isCancelled, let self else { return }
            apply(outcome)
        }
    }

    private func apply(_ outcome: SuiteOutcome) {
        running = false
        finishedOnce = true
        compileErrors = nil
        violations = nil
        emptyFile = false
        failure = nil
        warnings = []
        switch outcome {
        case .ran(let runs, let warnings):
            results = runs
            self.warnings = warnings
        case .compileFailed(let diagnostics):
            results = []
            compileErrors = diagnostics
        case .rejected(let found, let passed):
            results = passed
            violations = found
        case .failed(let message):
            results = []
            failure = message
        }

        if selection == .warnings, warnings.isEmpty { selection = nil }
        // Opens the first failed test; if the chosen one still fails, stays on it.
        if !selectionStillFails {
            if let firstFailure = results.firstIndex(where: { !$0.passed }) {
                selection = .test(firstFailure)
            } else if !results.isEmpty, selection == nil {
                selection = .test(0)
            }
        }

        let solved = allPassed
        if let reviewing {
            if solved {
                reviewing.passed()
                saveReview()
            }
            return
        }
        app.progress.update(exercise.id) {
            $0.solved = $0.solved || solved
            $0.passed = passedCount
            $0.total = total
        }
        if solved { app.study.record(.solved, exercise.id) }
    }

    private var selectionStillFails: Bool {
        guard case .test(let i) = selection, let run = result(i) else { return false }
        return !run.passed
    }

    // MARK: Editor

    /// Editor marks: the compiler errors and warnings, or the panic line and the program's
    /// complaints in the chosen test, while the code has the same lines as the run that produced
    /// them.
    var marks: [LineMark] {
        guard let tested = testedCode, Self.lineCount(tested) == Self.lineCount(code) else { return [] }
        let file = exercise.fileName
        if let violations {
            return violations.compactMap { v in v.line.map { LineMark(line: $0, message: v.reason, severity: .error) } }
        }
        if let errors = compileErrors {
            return errors.compactMap { d in d.line(in: file).map { LineMark(line: $0, message: d.message, severity: d.level == .error ? .error : .warning) } }
        }
        var marks = warnings.compactMap { d in d.line(in: file).map { LineMark(line: $0, message: d.message, severity: .warning) } }
        if case .test(let i) = selection, let run = result(i) {
            if let location = run.location, location.file == file {
                marks.append(LineMark(line: location.line, message: run.message ?? app.t("panic", "pânico"), severity: .error))
            }
            marks += run.diagnostics.compactMap { d in d.line(in: file).map { LineMark(line: $0, message: d.message, severity: .error) } }
        }
        return marks
    }

    // MARK: Explain

    /// The prefix of the keys of this run's explanations.
    var explainScope: String { "\(app.course.id.rawValue)/\(exercise.id)#\(runs)" }

    func compileReport(_ errors: [Diagnostic]) -> ErrorReport {
        .compile(errors, exercise: exercise, code: testedCode ?? code, course: app.course.id)
    }

    func testReport(_ run: TestResult) -> ErrorReport {
        let call = run.test.program.map { "$ " + $0.commandLine(runner: app.spec.scriptRunner, file: exercise.fileName) }
            ?? run.test.function.map { "\(app.spec.functionKeyword) \($0)" }
        let limit = (app.runner?.testTimeLimit ?? .seconds(3)).seconds
        return .test(run, call: call, timeLimit: limit, exercise: exercise, code: testedCode ?? code, course: app.course.id, language: app.language)
    }

    private static func lineCount(_ text: String) -> Int { text.reduce(1) { $1 == "\n" ? $0 + 1 : $0 } }

    // MARK: Prediction

    /// The marked option; after answering, the answer given.
    var choice: String?
    /// What the program really did, shown after the answer.
    private(set) var revealed: RunOutcome?
    private(set) var revealing = false

    /// The recorded answer, if the learner has already answered.
    var answered: String? { progress.prediction }
    var answeredRight: Bool { answered != nil && answered == exercise.prediction?.answer }

    /// Whether the answer was right and, when it wasn't, which one is, in Markdown.
    var verdict: (title: String, answer: String?)? {
        guard answered != nil else { return nil }
        let t = app.t
        if answeredRight {
            return (sawAnswer ? t("Right, after seeing the answer.", "Acertou, depois de ver a resposta.") : t("Right.", "Acertou."), nil)
        }
        return (t("Not this time.", "Não foi dessa vez."),
                exercise.prediction?.correctOption.map { t("The answer is: ", "A resposta é: ") + $0.label })
    }

    func answer() {
        guard let choice, answered == nil, let prediction = exercise.prediction else { return }
        app.progress.update(exercise.id) {
            $0.prediction = choice
            $0.solved = $0.solved || choice == prediction.answer
        }
        app.study.record(choice == prediction.answer ? .solved : .missed, exercise.id)
        reveal()
    }

    /// Really runs the program. When reopening an already answered exercise, runs it again instead
    /// of keeping the output in progress.
    func reveal() {
        guard let runner = app.runner, revealed == nil, !revealing else { return }
        revealing = true
        let exercise = self.exercise
        let course = app.course
        runTask = Task { [weak self, exercise] in
            let outcome = await runner.reveal(exercise, course: course)
            guard !Task.isCancelled, let self else { return }
            revealing = false
            revealed = outcome
        }
    }

    /// Whoever got it wrong saw what the answer was: getting it right afterwards doesn't count as a
    /// first-try hit.
    var sawAnswer: Bool { progress.sawSolution }

    /// Erases the answer, but not the "solved" of whoever already got it right once.
    func answerAgain() {
        if answered != nil, !progress.solved {
            app.progress.update(exercise.id) { $0.sawSolution = true }
            app.study.record(.solution, exercise.id)
        }
        runTask?.cancel()
        revealing = false
        revealed = nil
        choice = nil
        app.progress.update(exercise.id) { $0.prediction = nil }
    }
}
