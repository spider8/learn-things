import Foundation
import LearnCore
import LearnUI
import Observation
import CodeCore

/// Um exercício aberto: o código, a última rodada de testes e o que está escolhido nela.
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

    /// Refazendo o exercício na revisão do dia: o código começa do inicial e não toca no salvo.
    /// Até haver um resultado, ele e as dicas ficam à parte, para quem sai e volta continuar.
    private(set) var reviewing: ReviewRun?
    private var reviewHints = 0
    @ObservationIgnored private var restoring = false

    /// O resultado de cada teste da última rodada, na ordem de `exercise.tests`.
    private(set) var results: [TestResult] = []
    /// Os avisos do compilador numa rodada que compilou.
    private(set) var warnings: [Diagnostic] = []
    /// Os erros e avisos de uma rodada que não compilou (ou cuja sintaxe o `bash -n` recusou).
    private(set) var compileErrors: [Diagnostic]?
    /// As palavras proibidas que o código usou, numa rodada recusada antes de compilar.
    private(set) var violations: [Exercise.Violation]?
    /// O aluno pediu os testes com o arquivo em branco: não há o que compilar, e os erros falariam só
    /// do arquivo de testes.
    private(set) var emptyFile = false
    /// Falha do app, e não do código do aluno.
    private(set) var failure: String?
    private(set) var running = false
    private(set) var finishedOnce = false
    /// O código da última rodada, para as marcas do editor valerem só enquanto ele não muda.
    private(set) var testedCode: String?
    /// As rodadas que o aluno pediu (e as trocas de código): a explicação de um erro vale só para
    /// a rodada que o mostrou.
    private(set) var runs = 0

    /// O que o painel de baixo mostra: um teste, ou os avisos do compilador.
    var selection: TestSelection?

    enum TestSelection: Hashable {
        case test(Int)
        case warnings
    }

    @ObservationIgnored private var runTask: Task<Void, Never>?
    @ObservationIgnored private var autoRun: Task<Void, Never>?

    /// O aluno escreveu este item no outro idioma e ainda não neste.
    var keepsOtherCode: Bool { hasOtherCode && reviewing == nil && progress.code == nil }
    @ObservationIgnored private let hasOtherCode: Bool

    init(exercise: Exercise, app: CourseModel) {
        hasOtherCode = app.progress.hasCodeInOtherLanguage(exercise.id)
        self.exercise = exercise
        self.app = app
        code = app.progress.progress(exercise.id).code ?? exercise.starter
        choice = app.progress.progress(exercise.id).prediction
    }

    /// Para tudo o que ainda poderia gravar no progresso depois de ele ser zerado.
    func cancelPending() {
        runTask?.cancel()
        autoRun?.cancel()
    }

    /// O que o aluno deixou no meio e não está no progresso do outro idioma.
    var isUnfinished: Bool { reviewing != nil || choice != nil && answered == nil }

    /// O mesmo exercício noutro idioma: o código é o de lá, e o resto segue daqui.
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
        clearRun()
        restoring = true
        code = text
        restoring = false
    }

    /// Esquece a última rodada, que era de outro código.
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
    var passedCount: Int { results.filter(\.passed).count }
    var compiles: Bool { compileErrors == nil }
    var allPassed: Bool {
        finishedOnce && !running && compiles && violations == nil && failure == nil && total > 0 && passedCount == total
    }

    func result(_ index: Int) -> TestResult? {
        results.indices.contains(index) ? results[index] : nil
    }

    /// O resultado gravado, enquanto esta sessão não rodou nada (o app abriu agora, ou o idioma foi e
    /// voltou): o cabeçalho e o painel dizem o mesmo.
    var savedRun: (passed: Int, total: Int)? {
        guard !finishedOnce, canReset, progress.total > 0 else { return nil }
        return (progress.passed, progress.total)
    }

    /// O resultado da última rodada numa frase, para o painel e para o VoiceOver. As palavras de uma
    /// regra vêm entre crases.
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
        if allPassed {
            return total == 1 ? t("The test passed.", "O teste passou.")
                : total == 2 ? t("Both tests passed.", "Os dois testes passaram.") : t("All \(total) tests passed.", "Os \(total) testes passaram.")
        }
        if total == 1 { return t("The test failed.", "O teste falhou.") }
        return app.language.tests(passedCount, of: total) + t(" passed.", " passaram.")
    }

    // MARK: Navegação

    /// O exercício é de um guia a fundo, e não de um capítulo do curso.
    var fromGuide: Bool { app.course.chapter(id: exercise.chapter)?.part == .guide }

    var nextExercise: Exercise? { app.course.next(after: exercise) }
    /// Um exercício que ainda falta, para quem chegou ao último e deixou algum para trás.
    var pendingExercise: Exercise? { app.course.exercises.first { $0 != exercise && !app.progress.progress($0.id).solved } }

    func showNext() { nextExercise.map { app.route = .exercise($0.id) } }
    func showChapter() { app.route = .chapter(exercise.chapter) }

    /// O capítulo seguinte, quando este exercício fecha o dele e a leitura de lá ainda não foi feita:
    /// o passo depois de acertar é lê-la, e não o primeiro exercício de um assunto ainda não visto.
    var nextReading: Chapter? {
        guard let chapter = app.course.chapter(id: exercise.chapter), chapter.exercises.last == exercise,
              let next = app.nextChapter(after: chapter), !app.progress.isRead(next.id) else { return nil }
        return next
    }

    /// Debaixo de "Todos os testes passaram".
    var successText: String {
        let solved = app.solvedCount
        guard let reading = nextReading, solved < app.course.exercises.count else {
            return app.course.successMessage(after: exercise, solvedCount: solved)
        }
        return app.t("Next, the reading: \(reading.title)", "Agora, a leitura: \(reading.title)")
    }

    /// O que o cabeçalho diz do código que está no editor. `solved`, no progresso, quer dizer que
    /// algum código já passou: restaurado, mexido ou trocado, o de agora ainda precisa ser testado.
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

    // MARK: Rascunho

    /// O código roda sozinho: no Rascunho dá para ver o que ele imprime.
    var opensInPlayground: Bool { exercise.kind != .predict && app.spec.isProgram(code) }
    var confirmingPlayground = false

    /// Leva uma cópia do código ao Rascunho; antes de trocar o que o aluno escreveu lá, pergunta.
    func requestPlayground() {
        if app.playground.holdsOnlyAnExample { openPlayground() } else { confirmingPlayground = true }
    }

    func openPlayground() { app.playground.open(code) }

    // MARK: Dicas e solução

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

    /// Abre a solução; antes de resolver (e da primeira vez), pergunta.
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

    // MARK: Testes

    /// Depois de uma rodada que compilou e passou em alguma coisa, editar testa de novo sozinho,
    /// com calma, para não compilar a cada tecla.
    ///
    /// As tarefas daqui não seguram a sessão (`weak`): ela guarda o app em `unowned`, e uma rodada que
    /// sobrevivesse aos dois derrubaria o processo.
    private func scheduleAutoRun() {
        autoRun?.cancel()
        guard finishedOnce, compiles, passedCount > 0 else { return }
        autoRun = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(1500))
            guard !Task.isCancelled, let self else { return }
            runTests(automatic: true)
        }
    }

    /// `automatic` é a rodada que a edição dispara sozinha: ela não fecha a explicação que o
    /// aluno está lendo enquanto conserta.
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
        // Abre o primeiro teste que falhou; se o escolhido continua falhando, fica nele.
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

    /// Marcas no editor: os erros e avisos do compilador, ou a linha do pânico e as reclamações
    /// do programa no teste escolhido, enquanto o código tiver as mesmas linhas da rodada que as
    /// produziu.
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

    // MARK: Explicar

    /// O prefixo das chaves das explicações desta rodada.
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

    // MARK: Previsão

    /// A opção marcada; depois de responder, a resposta dada.
    var choice: String?
    /// O que o programa fez de verdade, mostrado depois da resposta.
    private(set) var revealed: RunOutcome?
    private(set) var revealing = false

    /// A resposta gravada, se o aluno já respondeu.
    var answered: String? { progress.prediction }
    var answeredRight: Bool { answered != nil && answered == exercise.prediction?.answer }

    func answer() {
        guard let choice, answered == nil, let prediction = exercise.prediction else { return }
        app.progress.update(exercise.id) {
            $0.prediction = choice
            $0.solved = $0.solved || choice == prediction.answer
        }
        app.study.record(choice == prediction.answer ? .solved : .missed, exercise.id)
        reveal()
    }

    /// Roda o programa de verdade. Ao reabrir um exercício já respondido, roda de novo em vez de
    /// guardar a saída no progresso.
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

    /// Quem errou viu qual era a resposta: acertar depois não vale como acerto de primeira.
    var sawAnswer: Bool { progress.sawSolution }

    /// Apaga a resposta, mas não o "resolvido" de quem já acertou uma vez.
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
