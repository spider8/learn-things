import Foundation
import LearnCore
import LearnUI
import Observation
import ParsersCore

/// O estado de um exercício aberto: código, resultados dos testes e o último "Experimentar".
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

    /// Refazendo o exercício na revisão do dia: o código começa do inicial e não toca no salvo.
    /// Até haver um resultado, ele e as dicas ficam à parte, para quem sai e volta continuar.
    private(set) var reviewing: ReviewRun?
    private var reviewHints = 0
    @ObservationIgnored private var restoring = false

    private(set) var results: [TestOutcome?]
    private(set) var compileError: CompileError?
    private(set) var running = false
    private(set) var finishedOnce = false
    /// Exercício recém-resolvido nesta execução (para a comemoração).
    private(set) var justSolved = false
    /// O código da última rodada e quantas rodadas começaram: a explicação de um erro vale só
    /// para a rodada que o mostrou.
    private(set) var testedCode: String?
    private(set) var runs = 0

    var tryInput: String {
        didSet { if reviewing == nil { app.progress.update(exercise.id) { $0.tryInput = tryInput } } }
    }
    /// A tela mostra a confirmação e a folha da solução; o pedido também vem do menu Exercício.
    var confirmingSolution = false
    var confirmingReset = false
    var showingSolution = false

    private(set) var trace: TraceResult?
    private(set) var traceInput = ""
    private(set) var tracing = false

    private var suiteTask: Task<Void, Never>?
    private var debounce: Task<Void, Never>?
    private var traceTask: Task<Void, Never>?

    /// O aluno escreveu este item no outro idioma e ainda não neste.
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

    /// Para tudo o que ainda poderia gravar no progresso depois de ele ser zerado.
    func cancelPending() {
        suiteTask?.cancel()
        debounce?.cancel()
        traceTask?.cancel()
    }

    /// O que o aluno deixou no meio e não está no progresso do outro idioma.
    var isUnfinished: Bool { reviewing != nil || tryInput != exercise.sample }

    /// O mesmo exercício noutro idioma: o código é o de lá, e o resto segue daqui.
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

    /// Guarda o rascunho da revisão; com o resultado, apaga.
    private func saveReview() {
        guard let run = reviewing else { return }
        app.progress.update(exercise.id) { $0.review = run.draft(code: code, hintsShown: reviewHints) }
    }

    /// Volta ao código salvo.
    func endReview() {
        guard let run = reviewing else { return }
        // Desistir também é um resultado.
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

    /// Quem já resolveu ou já viu a solução abre direto; os outros confirmam antes.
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

    /// O veredito na tela era do código que saiu.
    private func replaceCode(_ text: String) {
        guard text != code else { return }
        code = text
        replace(with: text)
        if app.progress.autoRun { scheduleRun() }
    }

    // MARK: Testes

    /// As tarefas daqui não seguram a sessão (`weak`): ela guarda o app em `unowned`, e uma rodada que
    /// sobrevivesse aos dois derrubaria o processo.
    private func scheduleRun() {
        debounce?.cancel()
        debounce = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(650))
            guard !Task.isCancelled, let self else { return }
            runTests(automatic: true)
        }
    }

    /// `automatic` é a rodada que a edição dispara sozinha: ela não fecha a explicação que o
    /// aluno está lendo enquanto conserta.
    func runTests(automatic: Bool = false) {
        debounce?.cancel()
        suiteTask?.cancel()
        let code = self.code
        let stream = app.runner.suite(code: code, exercise: exercise)
        results = Array(repeating: nil, count: exercise.tests.count)
        // Na rodada da edição, o erro fica até o primeiro resultado: tirá-lo e pô-lo de volta
        // levaria ao topo quem está lendo a explicação dele.
        if !automatic { compileError = nil }
        running = true
        justSolved = false
        testedCode = code
        if !automatic { runs += 1 }
        // O Experimentar na tela é de um código que não existe mais: refaz com a mesma entrada.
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

    /// O prefixo das chaves das explicações desta rodada.
    var explainScope: String { "parsers/\(exercise.id)#\(runs)" }

    func compileReport(_ error: CompileError) -> ErrorReport {
        .parsers(error, exercise: exercise, code: testedCode ?? code, language: app.language)
    }

    func testReport(_ outcome: TestOutcome) -> ErrorReport {
        .parsers(outcome, test: exercise.tests[outcome.index], exercise: exercise, code: testedCode ?? code,
                 ruleLine: ruleLine(outcome.error?.rule), language: app.language)
    }

    /// Marcas no editor: o erro de compilação ou a primeira exceção que aponta uma linha.
    var marks: [LineMark] {
        if let e = compileError, let line = e.line { return [LineMark(line: line, message: e.message)] }
        for r in results.compactMap({ $0 }) {
            guard let err = r.error, err.kind != "parse" else { continue }
            if let line = err.line ?? ruleLine(err.rule) { return [LineMark(line: line, message: err.message)] }
        }
        if let e = trace?.compileError, let line = e.line { return [LineMark(line: line, message: e.message)] }
        return []
    }

    /// Linha onde a função `name` é declarada no código atual.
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

    // MARK: Experimentar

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
