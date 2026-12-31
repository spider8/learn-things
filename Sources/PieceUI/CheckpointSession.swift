import Foundation
import LearnCore
import LearnUI
import Observation
import PieceCore

/// An open checkpoint: code, last test run, and selected step within it.
@MainActor
@Observable
package final class CheckpointSession {
    package let checkpoint: Checkpoint
    @ObservationIgnored unowned let app: any PieceCourse

    package var code: String {
        didSet {
            guard code != oldValue else { return }
            app.progress.update(checkpoint.id) { $0.code = code }
            scheduleAutoRun()
        }
    }

    /// Test names so the list renders before the first run.
    private(set) var names: [String] = []
    /// Result of each test from the last run, in `names` order.
    private(set) var results: [TestResult] = []
    private(set) var compileError: CompileError?
    /// App defect rather than student code error.
    private(set) var failure: String?
    private(set) var running = false
    private(set) var finishedOnce = false
    /// Code from the last run, so editor marks stay valid only while line count matches.
    private(set) var testedCode: String?
    /// Runs the student asked for: an error explanation belongs to the run that showed it.
    private(set) var runs = 0

    var selectedTest: Int? {
        didSet { if selectedTest != oldValue { selectedStep = selectedTest.flatMap(defaultStep) } }
    }
    var selectedStep: Int?

    @ObservationIgnored package let completer: TypeScriptCompleter
    @ObservationIgnored private var runTask: Task<Void, Never>?
    @ObservationIgnored private var autoRun: Task<Void, Never>?

    /// The learner wrote this item in the other language and not yet in this one.
    var keepsOtherCode: Bool { hasOtherCode && progress.code == nil }
    @ObservationIgnored private let hasOtherCode: Bool

    package init(checkpoint: Checkpoint, app: any PieceCourse) {
        hasOtherCode = app.progress.hasCodeInOtherLanguage(checkpoint.id)
        self.checkpoint = checkpoint
        self.app = app
        completer = app.pieces.completer(app.language)
        code = app.progress.progress(checkpoint.id).code ?? checkpoint.starter
    }

    func loadNames() async {
        guard names.isEmpty else { return }
        names = await app.pieces.testNames(checkpoint, language: app.language)
    }

    /// Stops any pending work that could write to progress after a reset or language switch.
    package func cancelPending() {
        runTask?.cancel()
        autoRun?.cancel()
    }

    var progress: CheckpointProgress { app.progress.progress(checkpoint.id) }
    var total: Int { names.count }
    var passedCount: Int { results.filter(\.passed).count }
    var allPassed: Bool { finishedOnce && !running && compileError == nil && failure == nil && total > 0 && passedCount == total }

    func result(_ index: Int) -> TestResult? {
        results.indices.contains(index) ? results[index] : nil
    }

    var selectedResult: TestResult? { selectedTest.flatMap(result) }

    /// One-sentence summary of the last run, for the panel and VoiceOver.
    var resultText: String? {
        guard finishedOnce, !running else { return nil }
        if compileError != nil { return app.t("The file does not compile.", "O arquivo não compila.") }
        if failure != nil { return app.t("Tests could not run.", "Os testes não rodaram.") }
        if allPassed { return app.t("All \(total) tests passed.", "Todos os \(total) testes passaram.") }
        return app.t("\(passedCount) of \(total) tests passed.", "\(passedCount) de \(total) testes passaram.")
    }

    /// The saved run, while this session has none: what the header and the panel say on reopening.
    var savedRun: (passed: Int, total: Int)? {
        guard !finishedOnce, canReset, progress.total > 0 else { return nil }
        // The last run may have been of another version; this one passed.
        if code == progress.passingCode { return (progress.total, progress.total) }
        return (progress.passed, progress.total)
    }

    // MARK: Toolbar & Checkpoint menu actions

    /// The step the summary offers once every test passes.
    var nextStep: (text: String, button: PieceAction?)? {
        switch app.nextStep(after: checkpoint) {
        case .piece(let next):
            (app.t("Next piece: \(next.title).", "Próxima peça: \(next.title)."),
             PieceAction(title: app.t("Next piece", "Próxima peça"), symbol: "arrow.right",
                         help: app.t("Open \(next.title) (⌘])", "Abrir \(next.title) (⌘])")) { self.show(next) })
        case .missing(let first, let count):
            (count == 1
                ? app.t("One piece of this part is left: \(first.title).", "Falta uma peça desta parte: \(first.title).")
                : app.t("\(count) pieces of this part are left. The first is \(first.title).",
                        "Faltam \(count) peças desta parte. A primeira é \(first.title)."),
             PieceAction(title: app.t("Missing piece", "Peça que falta"), symbol: "arrow.uturn.left",
                         help: app.t("Open \(first.title)", "Abrir \(first.title)")) { self.show(first) })
        case .partFinished(let part, let next):
            (part.finished, next.flatMap(start) ?? part.lab)
        case nil:
            nil
        }
    }

    /// The next part opens at its first unread chapter, or at its first piece.
    private func start(_ part: PiecePart) -> PieceAction? {
        let reading = part.readings.first { !app.progress.isRead($0.id) }
        guard let title = reading?.title ?? part.book.checkpoints.first?.title else { return nil }
        return PieceAction(title: app.t("Next part", "Próxima parte"), symbol: "arrow.right",
                           help: app.t("Open \(title)", "Abrir \(title)")) {
            if let reading { self.app.openReading(reading.id) } else { part.book.checkpoints.first.map(self.show) }
        }
    }

    private func show(_ other: Checkpoint) { app.openCheckpoint(other.id) }

    /// The course's own action in the toolbar and menu ("View in Network").
    var extraAction: PieceAction? { app.extraAction(for: checkpoint) }

    /// What the header says about the code in the editor. `solved`, in the progress, means some
    /// version passed: once reset, edited, or replaced, the current one still has to be tested.
    enum CodeState { case solved, solvedBefore, tested, untested }

    var codeState: CodeState {
        if allPassed { return .solved }
        if finishedOnce, failure == nil { return .tested }
        if code == progress.passingCode { return .solved }
        return progress.solved ? .solvedBefore : .untested
    }

    var canReset: Bool { code != checkpoint.starter }
    var confirmingReset = false

    func requestReset() {
        if canReset { confirmingReset = true }
    }

    // MARK: Hints & solution

    func showNextHint() {
        app.progress.update(checkpoint.id) { $0.hintsShown = min(checkpoint.hints.count, $0.hintsShown + 1) }
        app.study.record(.hint, checkpoint.id)
    }

    func hideHints() {
        app.progress.update(checkpoint.id) { $0.hintsShown = 0 }
    }

    /// Reference solution sheet and confirmation prompt before viewing it unsolved.
    var showingSolution = false
    var confirmingSolution = false

    /// Opens the solution; asks first if unsolved and not yet viewed.
    func requestSolution() {
        if progress.solved || progress.sawSolution { openSolution() } else { confirmingSolution = true }
    }

    func openSolution() {
        app.progress.update(checkpoint.id) { $0.sawSolution = true }
        app.study.record(.solution, checkpoint.id)
        showingSolution = true
    }

    func resetToStarter() { replaceCode(checkpoint.starter) }
    package func loadSolution() { replaceCode(checkpoint.solution) }

    private func replaceCode(_ text: String) {
        code = text
        forgetRun()
    }

    /// The verdict on screen was about the code that just left the editor.
    private func forgetRun() {
        cancelPending()
        running = false
        finishedOnce = false
        testedCode = nil
        results = []
        compileError = nil
        failure = nil
        selectedStep = nil
    }

    // MARK: Tests

    /// After a run with at least one passing test, edits gently re-run tests automatically.
    /// Prefix of this run's explanation keys.
    var explainScope: String { "\(app.study.course.rawValue)/\(checkpoint.id)#\(runs)" }

    func compileReport(_ error: CompileError) -> ErrorReport {
        .piece(error, checkpoint: checkpoint, code: testedCode ?? code, course: app.study.course)
    }

    func testReport(_ run: TestResult) -> ErrorReport {
        .piece(run, checkpoint: checkpoint, code: testedCode ?? code, course: app.study.course, timeLimit: Int(PieceRunner.testTimeLimit), language: app.language)
    }

    private func scheduleAutoRun() {
        autoRun?.cancel()
        guard finishedOnce, compileError == nil, passedCount > 0 else { return }
        autoRun = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(1200))
            guard !Task.isCancelled, let self else { return }
            runTests(automatic: true)
        }
    }

    /// `automatic` is the run an edit starts on its own: it keeps open the explanation the student
    /// is reading while fixing the code.
    package func runTests(automatic: Bool = false) {
        autoRun?.cancel()
        let code = self.code
        if running, code == testedCode { return }
        runTask?.cancel()
        running = true
        testedCode = code
        if !automatic { runs += 1 }
        let runner = app.pieces
        let checkpoint = self.checkpoint
        let language = app.language
        // Weak, like the scheduled run: the session holds the app `unowned`, so a run that outlived
        // both would crash.
        runTask = Task { [weak self, checkpoint] in
            let outcome = await runner.test(checkpoint, code: code, language: language)
            guard !Task.isCancelled, let self else { return }
            apply(outcome)
        }
    }

    private func apply(_ outcome: SuiteOutcome) {
        running = false
        finishedOnce = true
        compileError = nil
        failure = nil
        switch outcome {
        case .ran(let runs):
            results = runs
            if names.count != runs.count { names = runs.map(\.name) }
        case .compileFailed(let error):
            results = []
            compileError = error
        case .failed(let message):
            results = []
            failure = message
        }

        // Open the first failing test; if the selected one still fails, keep it.
        let firstFailure = results.firstIndex { !$0.passed }
        if let selectedTest, let run = result(selectedTest), !run.passed {
            selectedStep = defaultStep(selectedTest)
        } else {
            selectedTest = firstFailure ?? selectedTest ?? results.indices.first
            selectedStep = selectedTest.flatMap(defaultStep)
        }

        // The code that ran, not the editor's: the learner may have typed while the tests were running.
        let solved = allPassed
        if let testedCode {
            app.progress.update(checkpoint.id) {
                $0.record(run: testedCode, passed: passedCount, total: total, allPassed: solved)
            }
        }
        if solved { app.study.record(.solved, checkpoint.id) }
    }

    /// Default step when opening a test: the first failing step, or the last step.
    private func defaultStep(_ test: Int) -> Int? {
        guard let run = result(test), !run.steps.isEmpty else { return nil }
        return run.steps.firstIndex { !$0.ok } ?? run.steps.count - 1
    }

    // MARK: Editor

    /// Line marks in the editor: syntax error, or exception line of the selected step.
    var marks: [LineMark] {
        guard let tested = testedCode, Self.lineCount(tested) == Self.lineCount(code) else { return [] }
        if let error = compileError, let line = error.line {
            return [LineMark(line: line, message: error.message)]
        }
        if let line = errorLine, let message = errorStep?.error {
            return [LineMark(line: line, message: message)]
        }
        return []
    }

    /// Relevant exception step: the selected step, or the first with an error in the open test.
    var errorStep: TestStep? {
        guard let run = selectedResult else { return nil }
        if let i = selectedStep, run.steps.indices.contains(i), run.steps[i].error != nil { return run.steps[i] }
        return run.steps.first { $0.error != nil }
    }

    var errorLine: Int? {
        guard let at = errorStep?.at, at.file == checkpoint.id else { return nil }
        return at.line
    }

    private static func lineCount(_ text: String) -> Int { text.reduce(1) { $1 == "\n" ? $0 + 1 : $0 } }
}
