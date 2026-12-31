import SQLCore
import LearnCore
import LearnUI
import Observation

/// O que os cartões de um capítulo já mostraram. A pilha da página é preguiçosa e refaz o cartão que
/// sai da vista: guardado aqui, o veredito ainda está lá quando o aluno rola de volta.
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

    /// Entrar ou sair da revisão do dia começa o cartão de novo, sem a solução aberta, mesmo fora da vista.
    func restart(_ id: String) {
        attempts[id]?.clear()
        attempts[id]?.showSolution = false
    }

    /// O banco store foi restaurado: os resultados dos exemplos eram do que não existe mais.
    func forgetExamples() {
        for example in examples.values { example.output = nil }
    }
}

/// A última execução ou verificação de um exercício do guia.
@MainActor
@Observable
final class GuideAttempt {
    enum Busy { case running, checking }

    var output: ScriptRun?
    var verdict: GuideVerdict?
    /// Quantas vezes o aluno verificou.
    var count = 0
    /// O código da última verificação, que é o que o Explicar manda ao modelo.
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

/// A última execução de um exemplo do capítulo.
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
