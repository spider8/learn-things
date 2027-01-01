import Foundation
import LearnCore
import LearnUI
import Observation
import SQLCore

/// The state of an open exercise: code, test results and the last "Experimentar".
@MainActor
@Observable
final class ExerciseSession {
    private(set) var exercise: Exercise
    @ObservationIgnored unowned let app: CourseModel
    @ObservationIgnored private var adoptingTranslation = false

    var code: String {
        didSet {
            guard code != oldValue, !adoptingTranslation else { return }
            if reviewing == nil { app.progress.update(exercise.id) { $0.code = code } } else { saveReview() }
            scheduleAutoRun()
        }
    }

    /// Redoing the exercise in the day's review: the code starts from the starter one and doesn't
    /// touch the saved one. Until there is a result, it and the hints are kept apart, for whoever
    /// leaves and comes back to go on.
    private(set) var reviewing: ReviewRun?
    private var reviewHints = 0

    private(set) var results: [TestOutcome?]
    /// Message of the `forbid` rule the code broke: the tests don't even run.
    private(set) var forbidMessage: String?
    /// Database failure while grading (connection dropped, server stopped), which isn't the code's fault.
    private(set) var failure: String?
    private(set) var running = false
    private(set) var finishedOnce = false
    /// The screen shows the confirmations and the solution sheet; the request also comes from the
    /// menu and the panel.
    var confirmingSolution = false
    var confirmingReset = false
    var showingSolution = false
    /// Code of the last grading run, to point at lines and decide whether it's worth testing again.
    private(set) var testedCode: String?
    /// How many runs have started: an error's explanation only applies to the run that showed it.
    private(set) var runs = 0
    /// Solved in this grading run (for the celebration).
    private(set) var justSolved = false

    /// Experimentar scenario: 0 is the original database; k uses test k's setup.
    var tryScenario = 0
    var tryPlan = true
    private(set) var tryResult: ScriptRun?
    private(set) var tryCode: String?
    private(set) var tryFailure: String?
    private(set) var trying = false

    @ObservationIgnored private var suiteTask: Task<Void, Never>?
    @ObservationIgnored private var autoRun: Task<Void, Never>?
    @ObservationIgnored private var tryTask: Task<Void, Never>?
    private(set) var tryTicket: QueryTicket?

    init(exercise: Exercise, app: CourseModel) {
        self.exercise = exercise
        self.app = app
        code = app.progress.progress(exercise.id).code ?? exercise.starter
        results = Array(repeating: nil, count: exercise.tests.count)
    }

    /// The same exercise in the other language. Tests and SQL are identical; if the learner never
    /// touched the code, the starter follows the language (its comments are translated).
    func setExercise(_ translated: Exercise) {
        exercise = translated
        guard reviewing == nil, app.progress.progress(translated.id).code == nil else { return }
        adoptingTranslation = true
        code = translated.starter
        adoptingTranslation = false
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
        adoptingTranslation = true
        code = text
        adoptingTranslation = false
        results = Array(repeating: nil, count: exercise.tests.count)
        forbidMessage = nil
        failure = nil
        running = false
        finishedOnce = false
        testedCode = nil
        justSolved = false
        trying = false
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
    var passedCount: Int { results.compactMap { $0 }.filter(\.passed).count }
    var failedCount: Int { results.compactMap { $0 }.filter { !$0.passed }.count }
    var allPassed: Bool { finishedOnce && !running && forbidMessage == nil && failure == nil && passedCount == total }

    var nextExercise: Exercise? {
        app.book.exercises.drop { $0.id != exercise.id }.dropFirst().first
    }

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

    var canReset: Bool { code != exercise.starter }

    func requestReset() {
        if canReset { confirmingReset = true }
    }

    func dismissSolvedBanner() { justSolved = false }

    func resetToStarter() { replaceCode(exercise.starter) }
    func loadSolution() { replaceCode(exercise.solution) }

    /// Stops everything that could still write to progress after it has been reset.
    func cancelPending() {
        suiteTask?.cancel()
        autoRun?.cancel()
        tryTask?.cancel()
    }

    /// The verdict on screen was for the code that is gone.
    private func replaceCode(_ text: String) {
        guard text != code else { return }
        code = text
        replace(with: text)
    }

    /// After a grading run that got something right, editing tests again on its own, without rushing.
    private func scheduleAutoRun() {
        autoRun?.cancel()
        guard finishedOnce, forbidMessage == nil, passedCount > 0 else { return }
        autoRun = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(1200))
            guard !Task.isCancelled, let self else { return }
            runTests(automatic: true)
        }
    }

    /// `automatic` is the run that editing triggers on its own: it doesn't close the explanation
    /// the learner is reading while fixing.
    func runTests(automatic: Bool = false) {
        autoRun?.cancel()
        let code = self.code
        if running, code == testedCode { return }
        let lang = app.language
        guard app.db.isReady else {
            failure = app.db.hasFailed ? app.db.notReadyText : lang.t("PostgreSQL is still starting up. Try again in a few seconds.", "O PostgreSQL ainda está iniciando. Tente de novo em alguns segundos.")
            return
        }
        suiteTask?.cancel()
        results = Array(repeating: nil, count: total)
        forbidMessage = nil
        failure = nil
        justSolved = false
        testedCode = code
        if !automatic { runs += 1 }

        let plain = SQLText.stripComments(code)
        if let rule = exercise.forbid.first(where: { Self.matches(plain, $0.pattern) }) {
            forbidMessage = rule.message
            running = false
            finish()
            return
        }

        running = true
        let ex = exercise
        let (stream, sink) = AsyncStream.makeStream(of: TestOutcome.self)
        let db = app.db
        let grading = Task { () -> String? in
            defer { sink.finish() }
            do {
                try await db.grade { c in
                    for i in ex.tests.indices {
                        let outcome = try PlaygroundGrader.run(c, exercise: ex, testIndex: i, code: code, language: lang)
                        if case .terminated = sink.yield(outcome) { return }
                    }
                }
                return nil
            } catch let e as PGError {
                return e.message
            } catch {
                return error.localizedDescription
            }
        }
        follow(stream, grading: grading, language: lang)
    }

    /// Shows each result as it arrives. The task doesn't retain the session (`weak`): the session
    /// holds the app as `unowned`, and a grading run that outlived both would crash the process.
    func follow(_ stream: AsyncStream<TestOutcome>, grading: Task<String?, Never>, language lang: AppLanguage) {
        suiteTask = Task { [weak self] in
            for await outcome in stream {
                guard !Task.isCancelled, let self else { return }
                results[outcome.index] = outcome
            }
            let error = await grading.value
            guard !Task.isCancelled, let self else { return }
            if let error { failure = lang.t("Grading stopped: \(error)", "A correção parou: \(error)") }
            running = false
            finish()
        }
    }

    /// The last run's result in one sentence, for VoiceOver.
    var resultText: String? {
        guard !running else { return nil }
        if let failure { return failure }
        guard finishedOnce else { return nil }
        if let forbidMessage { return app.language.t("Tests did not run. ", "Os testes não rodaram. ") + forbidMessage }
        return app.language.testsResult(passedCount, of: total)
    }

    /// The prefix of the keys of this run's explanations.
    var explainScope: String { "sql/\(exercise.id)#\(runs)" }

    func errorReport(_ error: PGError, line: Int) -> ErrorReport {
        .sql(error, line: line, exercise: exercise, code: testedCode ?? code)
    }

    func testReport(_ outcome: TestOutcome) -> ErrorReport {
        .sql(outcome, test: exercise.tests[outcome.index], exercise: exercise, code: testedCode ?? code, language: app.language)
    }

    private func finish() {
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
        let passed = forbidMessage == nil ? passedCount : 0
        app.progress.update(exercise.id) {
            $0.solved = $0.solved || all
            $0.passed = passed
            $0.total = total
        }
        if all { app.study.record(.solved, exercise.id) }
        justSolved = all && !was
    }

    /// The first test that stopped on a code error, with the line where the command broke.
    var firstError: (outcome: TestOutcome, line: Int)? {
        guard let src = testedCode else { return nil }
        for r in results.compactMap({ $0 }) {
            guard r.why == .error, let e = r.error, let start = r.errorStart else { continue }
            let offset = start + max(0, (e.position ?? 1) - 1)
            return (r, SQLText.lineColumn(src, offset: offset).line)
        }
        return nil
    }

    /// Marks in the editor: the error from the tests or from Experimentar, while the code has the
    /// same lines as the run that produced it.
    var marks: [LineMark] {
        let lines = Self.lineCount(code)
        if let hit = firstError, let src = testedCode, Self.lineCount(src) == lines {
            let e = hit.outcome.error
            return [LineMark(line: hit.line, message: [e?.code, e?.message].compactMap { $0 }.joined(separator: ": "))]
        }
        if let run = tryResult, let src = tryCode, Self.lineCount(src) == lines, let mark = run.errorLine(in: src) {
            return [mark]
        }
        return []
    }

    /// Exercise traps the last grading run triggered.
    var trapsHit: [Exercise.Trap] {
        guard finishedOnce, !running, forbidMessage == nil, let src = testedCode else { return [] }
        let done = results.compactMap { $0 }
        let plain = SQLText.stripComments(src)
        return exercise.traps.filter { trap in
            if trap.on == "timeout" { return done.contains { $0.why == .timeout } }
            if trap.on.hasPrefix("code:") {
                let code = String(trap.on.dropFirst(5))
                return done.contains { $0.error?.code == code }
            }
            guard done.contains(where: { !$0.passed }) else { return false }
            return trap.pattern.map { Self.matches(plain, $0) } ?? true
        }
    }

    func runTry() {
        tryTask?.cancel()
        let lang = app.language
        guard app.db.isReady else {
            tryFailure = app.db.notReadyText
            return
        }
        let ex = exercise
        let code = self.code
        let explain = tryPlan
        let setup = exercise.tests.indices.contains(tryScenario - 1) ? exercise.tests[tryScenario - 1].setup : ""
        let db = app.db
        let ticket = QueryTicket()
        tryTicket = ticket
        trying = true
        tryFailure = nil
        tryTask = Task { [weak self] in
            do {
                let run = try await db.run(ticket) { c in
                    try ScriptRunner.tryRun(c, code, searchPath: ex.searchPath, prep: ex.prep, setup: setup,
                                            explain: explain, timeoutMs: ex.limitMs + 7000, language: lang)
                }
                guard !Task.isCancelled, let self else { return }
                tryResult = run
                tryCode = code
            } catch {
                guard !Task.isCancelled, let self else { return }
                tryFailure = (error as? PGError)?.message ?? error.localizedDescription
            }
            self?.trying = false
        }
    }

    func stopTry() {
        app.db.cancel(tryTicket)
    }

    /// Runs Experimentar in a test's scenario.
    func openInTry(test index: Int) {
        tryScenario = exercise.tests[index].setup.isEmpty ? 0 : index + 1
        runTry()
    }

    /// The exercise patterns are JavaScript regexes with the `i` flag.
    static func matches(_ text: String, _ pattern: String) -> Bool {
        text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    private static func lineCount(_ text: String) -> Int { text.reduce(1) { $1 == "\n" ? $0 + 1 : $0 } }
}
