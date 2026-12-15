import Foundation
import LearnCore
import LearnUI
import Observation
import SQLCore

/// O estado de um exercício aberto: código, resultado dos testes e o último "Experimentar".
@MainActor
@Observable
final class ExerciseSession {
    private(set) var exercise: Exercise
    @ObservationIgnored unowned let app: CourseModel
    @ObservationIgnored private var adoptingTranslation = false

    var code: String {
        didSet {
            guard code != oldValue, !adoptingTranslation else { return }
            if reviewing == nil { app.progress.update(exercise.id) { $0.code = code } }
            scheduleAutoRun()
        }
    }

    /// Refazendo o exercício na revisão do dia: o código começa do inicial, e nem ele nem as
    /// dicas vão para o progresso.
    private(set) var reviewing: ReviewRun?
    private var reviewHints = 0

    private(set) var results: [TestOutcome?]
    /// Mensagem da regra `forbid` que o código quebrou: os testes nem rodam.
    private(set) var forbidMessage: String?
    /// Falha do banco ao corrigir (conexão caiu, servidor parado), que não é culpa do código.
    private(set) var failure: String?
    private(set) var running = false
    private(set) var finishedOnce = false
    /// Código da última correção, para apontar linhas e decidir se vale testar de novo.
    private(set) var testedCode: String?
    /// Quantas rodadas começaram: a explicação de um erro vale só para a rodada que o mostrou.
    private(set) var runs = 0
    /// Resolvido nesta correção (para a comemoração).
    private(set) var justSolved = false

    /// Cenário do Experimentar: 0 é o banco original; k usa o setup do teste k.
    var tryScenario = 0
    var tryPlan = true
    private(set) var tryResult: ScriptRun?
    private(set) var tryCode: String?
    private(set) var tryFailure: String?
    private(set) var trying = false

    @ObservationIgnored private var suiteTask: Task<Void, Never>?
    @ObservationIgnored private var autoRun: Task<Void, Never>?
    @ObservationIgnored private var tryTask: Task<Void, Never>?

    init(exercise: Exercise, app: CourseModel) {
        self.exercise = exercise
        self.app = app
        code = app.progress.progress(exercise.id).code ?? exercise.starter
        results = Array(repeating: nil, count: exercise.tests.count)
    }

    /// O mesmo exercício no outro idioma. Testes e SQL são idênticos; se o aluno nunca mexeu no
    /// código, o inicial acompanha o idioma (os comentários dele são traduzidos).
    func setExercise(_ translated: Exercise) {
        exercise = translated
        guard reviewing == nil, app.progress.progress(translated.id).code == nil else { return }
        adoptingTranslation = true
        code = translated.starter
        adoptingTranslation = false
    }

    func beginReview(_ run: ReviewRun) {
        reviewing = run
        reviewHints = 0
        replace(with: exercise.starter)
    }

    /// Volta ao código salvo.
    func endReview() {
        guard reviewing != nil else { return }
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
        runs += 1
    }

    /// O que vale para as telas: o salvo, ou o da revisão em andamento.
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

    var nextExercise: Exercise? { neighbor(1) }
    var previousExercise: Exercise? { neighbor(-1) }

    private func neighbor(_ delta: Int) -> Exercise? {
        let all = app.book.exercises
        guard let i = all.firstIndex(where: { $0.id == exercise.id }), all.indices.contains(i + delta) else { return nil }
        return all[i + delta]
    }

    func showNextHint() {
        if let reviewing {
            reviewHints = min(exercise.hints.count, reviewHints + 1)
            return reviewing.hintShown()
        }
        app.progress.update(exercise.id) { $0.hintsShown = min(exercise.hints.count, $0.hintsShown + 1) }
        app.study.record(.hint, exercise.id)
    }

    func hideHints() {
        if reviewing != nil { return reviewHints = 0 }
        app.progress.update(exercise.id) { $0.hintsShown = 0 }
    }

    func noteSolutionSeen() {
        if let reviewing { return reviewing.solutionOpened() }
        app.progress.update(exercise.id) { $0.sawSolution = true }
        app.study.record(.solution, exercise.id)
    }

    func dismissSolvedBanner() { justSolved = false }

    func resetToStarter() { replaceCode(exercise.starter) }
    func loadSolution() { replaceCode(exercise.solution) }

    /// Para tudo o que ainda poderia gravar no progresso depois de ele ser zerado.
    func cancelPending() {
        suiteTask?.cancel()
        autoRun?.cancel()
        tryTask?.cancel()
    }

    private func replaceCode(_ text: String) {
        code = text
        autoRun?.cancel()
    }

    /// Depois de uma correção que acertou alguma coisa, editar testa de novo sozinho, com calma.
    private func scheduleAutoRun() {
        autoRun?.cancel()
        guard finishedOnce, forbidMessage == nil, passedCount > 0 else { return }
        autoRun = Task {
            try? await Task.sleep(for: .milliseconds(1200))
            guard !Task.isCancelled else { return }
            runTests(automatic: true)
        }
    }

    /// `automatic` é a rodada que a edição dispara sozinha: ela não fecha a explicação que o
    /// aluno está lendo enquanto conserta.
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
        suiteTask = Task {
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
            for await outcome in stream {
                guard !Task.isCancelled else { break }
                results[outcome.index] = outcome
            }
            let error = await grading.value
            guard !Task.isCancelled else { return }
            if let error { failure = lang.t("Grading stopped: \(error)", "A correção parou: \(error)") }
            running = false
            finish()
        }
    }

    /// O prefixo das chaves das explicações desta rodada.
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
            if all { reviewing.passed() }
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

    /// O primeiro teste que parou num erro do código, com a linha onde o comando quebrou.
    var firstError: (outcome: TestOutcome, line: Int)? {
        guard let src = testedCode else { return nil }
        for r in results.compactMap({ $0 }) {
            guard r.why == .error, let e = r.error, let start = r.errorStart else { continue }
            let offset = start + max(0, (e.position ?? 1) - 1)
            return (r, SQLText.lineColumn(src, offset: offset).line)
        }
        return nil
    }

    /// Marcas no editor: o erro dos testes ou do Experimentar, enquanto o código tiver as
    /// mesmas linhas da execução que o produziu.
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

    /// Armadilhas do exercício que a última correção disparou.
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
        trying = true
        tryFailure = nil
        tryTask = Task {
            do {
                let run = try await db.run { c in
                    try ScriptRunner.tryRun(c, code, searchPath: ex.searchPath, prep: ex.prep, setup: setup,
                                            explain: explain, timeoutMs: ex.limitMs + 7000, language: lang)
                }
                guard !Task.isCancelled else { return }
                tryResult = run
                tryCode = code
            } catch {
                guard !Task.isCancelled else { return }
                tryFailure = (error as? PGError)?.message ?? error.localizedDescription
            }
            trying = false
        }
    }

    func stopTry() {
        app.db.cancelRunning()
    }

    /// Roda o Experimentar no cenário de um teste.
    func openInTry(test index: Int) {
        tryScenario = exercise.tests[index].setup.isEmpty ? 0 : index + 1
        runTry()
    }

    /// Os padrões dos exercícios são regex de JavaScript com a flag `i`.
    static func matches(_ text: String, _ pattern: String) -> Bool {
        text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    private static func lineCount(_ text: String) -> Int { text.reduce(1) { $1 == "\n" ? $0 + 1 : $0 } }
}
