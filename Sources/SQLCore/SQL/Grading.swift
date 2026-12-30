import Foundation
import LearnCore

/// O resultado de um teste de exercício do playground.
public struct TestOutcome: Hashable, Sendable {
    public enum Why: String, Sendable { case empty, stmts, setup, error, rows, verify, probe, plan, timeout }

    public let index: Int
    public var passed = false
    public var why: Why?
    public var reason = ""
    public var ms: Double = 0
    public var error: PGError?
    /// Onde começa, no código do usuário, o comando que falhou.
    public var errorStart: Int?
    public var got: PGResult?
    public var gotTotal = 0
    public var expected: PGResult?
    public var expectedTotal = 0
    public var comparison: RowComparison?
    public var probeCode: String?
    public var probeMessage: String?
    public var plan: Plan?
    /// O código tem BEGIN, COMMIT ou ROLLBACK, e o ROLLBACK desfez o que veio antes dele.
    public var controlsTx = false
    public var undoesTx = false
    public var statementCount = 0
}

public enum PlaygroundGrader {
    static let display = 120

    /// Roda um teste sobre o código do usuário. Tudo acontece dentro de BEGIN … ROLLBACK, e o
    /// esperado sai da solução de referência rodada no mesmo cenário, no mesmo banco.
    public static func run(_ c: PGConnection, exercise ex: Exercise, testIndex: Int, code: String, language: AppLanguage = .en) throws -> TestOutcome {
        let t = ex.tests[testIndex]
        let t0 = nowMs()
        var res = TestOutcome(index: testIndex)
        let all = SQLText.split(code)
        let stmts = all.filter { !SQLText.isTxControl($0.text) }
        res.controlsTx = stmts.count < all.count
        res.undoesTx = all.contains { SQLText.undoesTx($0.text) }
        res.statementCount = stmts.count
        guard !stmts.isEmpty else {
            res.why = .empty
            res.reason = language.t("The editor is empty (comments only).", "O editor está vazio (só comentários).")
            res.ms = nowMs() - t0
            return res
        }
        if t.check == .stmts {
            let max = t.max ?? 1
            if stmts.count <= max { res.passed = true }
            else {
                res.why = .stmts
                res.reason = language.t(
                    "Your code has \(stmts.count) statements; the exercise asks for \(max == 1 ? "a single one" : "at most \(max)").",
                    "Seu código tem \(stmts.count) comandos; o exercício pede \(max == 1 ? "um só" : "no máximo \(max)")."
                )
            }
            res.ms = nowMs() - t0
            return res
        }

        var expected: PGResult?
        if t.check == .rows || t.check == .state {
            let sol = try scenario(c, ex, t) { () -> PGResult? in
                var last: PGResult?
                for s in SQLText.split(ex.solution) where !SQLText.isTxControl(s.text) {
                    let r = try c.execNow(s.text).result
                    if r.hasRows { last = r }
                }
                if t.check == .state, let verify = t.verify { return try c.execNow(verify).result }
                return last
            }
            switch sol {
            case .failure(let message):
                res.why = .setup
                res.reason = language.t(
                    "Scenario setup failed (exercise bug): \(message)",
                    "A preparação do cenário falhou (erro do exercício): \(message)"
                )
                res.ms = nowMs() - t0
                return res
            case .success(let r): expected = r
            }
        }

        // O cenário entra na transação antes da resposta, e o ROLLBACK de `scenario` a desfaz.
        var nested = NestedTransaction(all, hasSetup: true)
        let outcome = try scenario(c, ex, t, opening: nested.opening) { () -> TestOutcome in
            var out = res
            var last: PGResult?
            var lastQuery: String?
            try c.execNow("SET LOCAL statement_timeout = \(ex.limitMs)")
            for s in all {
                do {
                    let r = try nested.execute(s.text, on: c).result
                    if r.hasRows { last = r }
                    if SQLText.isQueryish(s.text) { lastQuery = s.text }
                } catch let e as PGError {
                    out.why = e.code == PGError.canceledCode ? .timeout : .error
                    out.error = e
                    out.errorStart = s.start
                    out.reason = e.code == PGError.canceledCode
                        ? language.t("The statement ran past \(language.seconds(ms: ex.limitMs)) and was interrupted.", "O comando passou de \(language.seconds(ms: ex.limitMs)) e foi interrompido.")
                        : e.message
                    return out
                }
            }
            try c.execNow("SET LOCAL statement_timeout = 0")
            out.got = last.map(trimmed)
            out.gotTotal = last?.rows.count ?? 0
            switch t.check {
            case .rows:
                guard let expected else { break }
                let cmp = ResultCompare.compare(user: last, expected: expected, ordered: t.ordered, names: t.names, language: language)
                out.comparison = cmp
                out.expected = trimmed(expected)
                out.expectedTotal = expected.rows.count
                out.passed = cmp.ok
                if !cmp.ok { out.why = .rows; out.reason = cmp.reason }
            case .state:
                guard let expected, let verify = t.verify else { break }
                let r: PGResult
                do { r = try c.execNow(verify).result }
                catch let e as PGError {
                    out.why = .verify
                    out.reason = language.t(
                        "The verification query failed after your code: \(e.message)",
                        "A consulta de verificação falhou depois do seu código: \(e.message)"
                    )
                    return out
                }
                let cmp = ResultCompare.compare(user: r, expected: expected, ordered: t.ordered, names: false, source: .verification, language: language)
                out.got = trimmed(r)
                out.gotTotal = r.rows.count
                out.expected = trimmed(expected)
                out.expectedTotal = expected.rows.count
                out.comparison = cmp
                out.passed = cmp.ok
                if !cmp.ok {
                    out.why = .rows
                    // O código que só prepara uma consulta não muda o banco: o que saiu errado foi o que ela devolve.
                    let prepared = SQLText.leadingWords(verify, count: 1) == "EXECUTE"
                    out.reason = (prepared
                        ? language.t("The prepared query did not return the expected rows. ", "A consulta preparada não devolveu as linhas esperadas. ")
                        : language.t("The database state does not match what is expected. ", "O estado do banco não é o esperado. ")) + cmp.reason
                }
            case .probe:
                guard let sql = t.sql, let expect = t.expect else { break }
                try c.execNow("SAVEPOINT probe_sp")
                var code = "ok", msg = ""
                do { try c.execNow(sql) } catch let e as PGError { code = e.code ?? language.t("error", "erro"); msg = e.message }
                try c.execNow("ROLLBACK TO SAVEPOINT probe_sp")
                out.probeCode = code
                out.probeMessage = msg
                if code == expect { out.passed = true }
                else {
                    out.why = .probe
                    if expect == "ok" {
                        out.reason = language.t(
                            "The statement should have been accepted, but failed: \(msg)",
                            "O comando deveria ser aceito, mas falhou: \(msg)"
                        )
                    } else if code == "ok" {
                        out.reason = language.t(
                            "The statement was accepted, but should have been rejected (\(expect)).",
                            "O comando foi aceito, mas deveria ser recusado (\(expect))."
                        )
                    } else {
                        out.reason = language.t(
                            "Rejected with \(code) (\(msg)); expected \(expect).",
                            "Foi recusado com \(code) (\(msg)); o esperado era \(expect)."
                        )
                    }
                }
            case .plan:
                let target = t.target == "$last" ? lastQuery : t.target
                guard let target else {
                    out.why = .plan
                    out.reason = language.t(
                        "Could not find a query in your code to analyze its plan.",
                        "Não encontrei uma consulta no seu código para analisar o plano."
                    )
                    return out
                }
                let plan: Plan
                do {
                    let r = try c.execNow("EXPLAIN (FORMAT JSON) " + ScriptRunner.trimSemicolon(target)).result
                    guard let json = r.rows.first?.first ?? nil, let p = Plan(json: json) else {
                        out.why = .plan
                        out.reason = language.t("Could not parse the execution plan.", "Não consegui ler o plano.")
                        return out
                    }
                    plan = p
                } catch let e as PGError {
                    out.why = .error
                    out.error = e
                    out.reason = language.t("EXPLAIN failed: \(e.message)", "O EXPLAIN falhou: \(e.message)")
                    return out
                }
                out.plan = plan
                let hay = plan.testLines.joined(separator: "\n")
                let miss = t.has.filter { hay.range(of: $0, options: .regularExpression) == nil }
                let bad = t.not.filter { hay.range(of: $0, options: .regularExpression) != nil }
                if miss.isEmpty, bad.isEmpty { out.passed = true }
                else {
                    out.why = .plan
                    var parts: [String] = []
                    if !miss.isEmpty {
                        parts.append(language.t("missing ", "falta ") + (t.hasText ?? miss.joined(separator: ", ")))
                    }
                    if !bad.isEmpty {
                        let found = bad.map { pattern -> String in
                            let line = plan.testLines.first { $0.range(of: pattern, options: .regularExpression) != nil } ?? pattern
                            let node = shortNode(line).replacingOccurrences(of: #" on \w+$"#, with: "", options: .regularExpression)
                            if pattern.hasPrefix("\\{"), pattern.hasSuffix("\\}") {
                                return String(pattern.dropFirst(2).dropLast(2)) + language.t(" in ", " em ") + node
                            }
                            return node
                        }
                        var seen = Set<String>()
                        parts.append(language.t("the plan still has ", "o plano ainda tem ") + found.filter { seen.insert($0).inserted }.joined(separator: ", "))
                    }
                    out.reason = language.t("Not yet: ", "Ainda não: ") + parts.joined(separator: "; ") + "."
                }
            case .stmts:
                break
            }
            return out
        }
        switch outcome {
        case .failure(let message):
            res.why = .setup
            res.reason = language.t(
                "Scenario setup failed (exercise bug): \(message)",
                "A preparação do cenário falhou (erro do exercício): \(message)"
            )
            res.ms = nowMs() - t0
            return res
        case .success(var o):
            o.ms = nowMs() - t0
            return o
        }
    }

    enum Scenario<T> { case success(T), failure(String) }

    /// BEGIN, search_path, prep do exercício e setup do teste; o corpo; ROLLBACK sempre.
    static func scenario<T>(_ c: PGConnection, _ ex: Exercise, _ t: ExerciseTest, opening: String = "BEGIN", _ body: () throws -> T) throws -> Scenario<T> {
        try c.execNow(opening)
        defer {
            _ = try? c.execNow("ROLLBACK")
            _ = try? c.execNow("DEALLOCATE ALL")
        }
        try c.execNow("SET LOCAL search_path TO \(ex.searchPath)")
        do {
            if !ex.prep.isEmpty { try ScriptRunner.execScript(c, ex.prep) }
            if !t.setup.isEmpty { try ScriptRunner.execScript(c, t.setup) }
        } catch let e as PGError {
            return .failure(e.message)
        }
        return .success(try body())
    }

    static func trimmed(_ r: PGResult) -> PGResult {
        var out = r
        if out.rows.count > display { out.rows = Array(out.rows.prefix(display)) }
        return out
    }

    static func shortNode(_ n: String) -> String {
        n.replacingOccurrences(of: #" \{[^}]+\}"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #" / [^\[]+?(?= \[| on |$)"#, with: "", options: .regularExpression)
    }
}

/// O veredito de um exercício do guia.
public struct GuideVerdict: Hashable, Sendable {
    public var ok: Bool
    public var reason: String
    public var user: ScriptRun?
    public var expected: PGResult?
    /// O plano obtido, nos exercícios que o conferem.
    public var plan: Plan?
    /// O que o corretor rodou depois da resposta, e que por isso é o último resultado de `user`.
    public var tail: Tail?
    /// A resposta foi recusada num caso extra: `user` e `expected` vêm dos dados dele, não dos da loja.
    public var inCase = false
    /// E o caso mudou as linhas das tabelas, e não só um índice ou um parâmetro.
    public var caseChangesRows = false
    /// Ressalva de uma resposta certa.
    public var note: String?

    public enum Tail: Hashable, Sendable { case verification, plan }
}

public enum GuideGrader {
    /// O prazo de cada comando da resposta, em milissegundos.
    static let timeLimit = 20_000

    /// Corrige um exercício do guia: primeiro com os dados da loja, depois em cada caso extra.
    public static func check(_ c: PGConnection, _ ex: GuideExercise, code: String, searchPath: String, language: AppLanguage = .en) throws -> GuideVerdict {
        let verdict = try checkInStore(c, ex, code: code, searchPath: searchPath, language: language)
        guard verdict.ok else { return undoing(verdict, ex, code, language) }
        for extra in ex.cases {
            if var refused = try refusal(c, ex, in: extra, code: code, searchPath: searchPath, language: language) {
                refused.inCase = !extra.setup.isEmpty
                refused.caseChangesRows = extra.changesRows
                return refused
            }
        }
        return verdict
    }

    /// O ROLLBACK da resposta costuma ser o motivo de o estado não bater, e a comparação das linhas não o diz.
    private static func undoing(_ verdict: GuideVerdict, _ ex: GuideExercise, _ code: String, _ language: AppLanguage) -> GuideVerdict {
        guard ex.check == .script || ex.check == .plan, verdict.user?.error == nil, SQLText.split(code).contains(where: { SQLText.undoesTx($0.text) }) else { return verdict }
        var said = verdict
        said.reason += language.t(" Your script's ROLLBACK undid what came before it: to keep the change, end the transaction with COMMIT.",
                                  " O ROLLBACK do seu script desfez o que veio antes dele: para a mudança ficar, termine a transação com COMMIT.")
        return said
    }

    /// BEGIN, COMMIT e ROLLBACK da resposta valem dentro de uma transação que o corretor desfaz. Num
    /// exercício de erro, e quando a própria solução precisa de comandos fora de uma transação, a resposta
    /// roda como foi escrita: lá importa em quantas transações cada passo ficou.
    private static func nestsTx(_ ex: GuideExercise) -> Bool {
        ex.check != .error && !SQLText.split(ex.solution).contains { SQLText.needsNoTx($0.text) }
    }

    /// O veredito que recusa a resposta num caso extra, ou nil se ela passa nele.
    private static func refusal(_ c: PGConnection, _ ex: GuideExercise, in extra: GuideExercise.Case, code: String,
                                searchPath: String, language: AppLanguage) throws -> GuideVerdict? {
        let tail = switch ex.check {
        case .script: extra.verify ?? ex.verify
        case .plan: extra.verify ?? ex.target
        // Num exercício de resultado, o caso pode conferir também o que a resposta gravou.
        case .result: extra.verify ?? ""
        case .error, .none: ""
        }
        // Um caso que abre ou fecha a transação de verdade precisa dela de verdade.
        let nests = nestsTx(ex) && !SQLText.split(extra.setup + "\n;\n" + tail).contains { SQLText.isTxControl($0.text) }
        func run(_ sql: String) throws -> ScriptRun {
            var run = try ScriptRunner.run(c, tail.isEmpty ? sql : sql + "\n;\n" + tail, searchPath: searchPath, setup: extra.setup, nestsTx: nests, keepsLocals: !tail.isEmpty, timeoutMs: timeLimit)
            run.inCopy = run.mode == .raw
            return run
        }
        // Quem cria ou altera uma tabela não responde nada sobre os dados da loja.
        let defines = ex.check == .script && ex.solution.range(of: #"^\s*(CREATE|ALTER)\b"#, options: [.regularExpression, .caseInsensitive]) != nil
        let prefix = defines
            ? language.t("Your script runs. We also ran a test \(extra.title), and there the result isn't what the exercise asks for. ",
                         "Seu script roda. Fizemos também um teste \(extra.title), e nele o resultado não é o que o exercício pede. ")
            : language.t("With the store's data, your answer is right. We also ran a test \(extra.title), and there it fails. ",
                         "Com os dados da loja, a resposta está certa. Fizemos também um teste \(extra.title), e nele ela falha. ")
        let u = try run(code)
        if let message = u.internalError { return brokenCase(message, language) }
        if ex.check == .error {
            guard let problem = errorProblem(u, ex, language: language) else { return nil }
            return GuideVerdict(ok: false, reason: prefix + problem, user: u)
        }
        // Fora de uma transação a rodada na loja não foi desfeita: o que ela criou com nome ainda existe.
        // Já o nome que o próprio cenário deixou no caminho é o que o caso quer testar.
        if u.mode == .raw, let e = u.error, let code = e.code, ["42P07", "42710"].contains(code),
           !e.message.split(separator: "\"").dropFirst().prefix(1).contains(where: { extra.setup.contains($0) }) { return nil }
        if let e = u.error {
            return GuideVerdict(ok: false, reason: prefix + (timeout(e, language) ?? language.t("PostgreSQL raised an error: \(e.message)", "O PostgreSQL deu um erro: \(e.message)")), user: u)
        }
        let s = try run(ex.solution)
        if let message = s.internalError ?? s.error?.message { return brokenCase(message, language) }
        var verdict = compare(u, s, ex, prefix: prefix, names: ex.check == .result && ex.names && tail.isEmpty, verifies: !tail.isEmpty, language: language)
        guard !verdict.ok else { return nil }
        if let text = sentence(extra.says, user: u.last, expected: s.last) {
            return GuideVerdict(ok: false, reason: text, user: tail.isEmpty ? u : u.ofAnswer(code.utf16.count, keepingResults: false))
        }
        if !tail.isEmpty { verdict.user = u.ofAnswer(code.utf16.count, keepingResults: true) }
        return verdict
    }

    /// A frase do caso para o que diferiu entre os dois resultados, com os valores do aluno no lugar.
    private static func sentence(_ says: [GuideExercise.Refusal], user: PGResult?, expected: PGResult?) -> String? {
        guard let user, let expected else { return says.first { $0.column == nil }?.text }
        let names = user.fields.map(\.name)
        for refusal in says {
            var row = user.rows.first
            if let column = refusal.column {
                guard let i = names.firstIndex(of: column), expected.fields.count == names.count,
                      let hit = zip(user.rows, expected.rows).first(where: { ResultCompare.canon($0[i]) != ResultCompare.canon($1[i]) })
                else { continue }
                row = hit.0
            }
            return zip(names, row ?? []).reduce(refusal.text) { $0.replacingOccurrences(of: "{\($1.0)}", with: $1.1 ?? "NULL") }
        }
        return nil
    }

    private static func timeout(_ e: PGError, _ language: AppLanguage) -> String? {
        guard e.timedOut else { return nil }
        return language.t(
            "Your code ran past the time limit of \(language.seconds(ms: Self.timeLimit)) and was stopped. Look for a join without its condition, which pairs every row with every other, or a recursive query that never ends.",
            "Seu código passou do tempo limite de \(language.seconds(ms: Self.timeLimit)) e foi interrompido. Procure um join sem a condição, que combina cada linha com todas as outras, ou uma consulta recursiva que não termina."
        )
    }

    private static func brokenCase(_ message: String, _ language: AppLanguage) -> GuideVerdict {
        GuideVerdict(ok: false, reason: language.t(
            "Scenario setup failed (exercise bug): \(message)",
            "A preparação do cenário falhou (erro do exercício): \(message)"
        ))
    }

    /// Por que a execução não provocou o erro pedido, ou nil se provocou.
    private static func errorProblem(_ u: ScriptRun, _ ex: GuideExercise, language: AppLanguage) -> String? {
        guard let e = u.error else {
            return language.t(
                "Your statement ran without error. The goal was to trigger error \(ex.expectError ?? "").",
                "Sua instrução executou sem erro. O objetivo era provocar o erro \(ex.expectError ?? "")."
            )
        }
        if let want = ex.expectError, e.code != want {
            return language.t(
                "It raised an error, but with code \(e.code ?? "?") (\(e.message)); expected \(want).",
                "Deu erro, mas com o código \(e.code ?? "?") (\(e.message)); o esperado era \(want)."
            )
        }
        let text = [e.message, e.detail ?? ""].joined(separator: "\n")
        if let place = ex.expectOn, text.range(of: place, options: .regularExpression) == nil {
            return language.t(
                "The code is the expected one (\(e.code ?? "?")), but this isn't the error the exercise asks for: \(e.message). Read the prompt again.",
                "O código é o esperado (\(e.code ?? "?")), mas este não é o erro que o exercício pede: \(e.message). Releia o enunciado."
            )
        }
        let failed = SQLText.stripComments(u.errorStatement?.sql ?? "")
        if ex.expectIn.contains(where: { failed.range(of: $0, options: [.regularExpression, .caseInsensitive]) == nil }) {
            return language.t(
                "The error is the expected one (\(e.code ?? "?")), but the statement that raised it isn't the one the exercise asks for. Read the prompt again.",
                "O erro é o esperado (\(e.code ?? "?")), mas o comando que o provocou não é o que o exercício pede. Releia o enunciado."
            )
        }
        return nil
    }

    private static func checkInStore(_ c: PGConnection, _ ex: GuideExercise, code: String, searchPath: String, language: AppLanguage) throws -> GuideVerdict {
        guard !code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return GuideVerdict(ok: false, reason: language.t(
                "Write your answer in the editor before checking.",
                "Escreva sua resposta no editor antes de verificar."
            ))
        }
        let nests = nestsTx(ex)
        func run(_ sql: String) throws -> ScriptRun {
            var run = try ScriptRunner.run(c, sql, searchPath: searchPath, nestsTx: nests, keepsLocals: ex.check == .script || ex.check == .plan, timeoutMs: timeLimit)
            // Sem o ROLLBACK do app, quem desfaz é a troca da cópia dos corretores, que também devolve o servidor.
            run.inCopy = run.mode == .raw
            return run
        }

        switch ex.check {
        case .none:
            return GuideVerdict(ok: true, reason: language.t(
                "Open-ended exercise: compare your answer with the annotated solution.",
                "Exercício aberto: compare sua resposta com a solução comentada."
            ))
        case .error:
            let u = try run(code)
            if let problem = errorProblem(u, ex, language: language) { return GuideVerdict(ok: false, reason: problem, user: u) }
            return GuideVerdict(ok: true, reason: "", user: u)
        case .result:
            let u = try run(code)
            if let e = u.error {
                return GuideVerdict(ok: false, reason: timeout(e, language) ?? language.t("Your query raised an error: \(e.message)", "Sua consulta gerou um erro: \(e.message)"), user: u)
            }
            let s = try run(ex.solution)
            if let e = s.error {
                return GuideVerdict(ok: false, reason: language.t("Error in reference solution: \(e.message)", "Erro na solução de referência: \(e.message)"), user: u)
            }
            // O resultado certo ainda pode ter vindo do que o enunciado proíbe. Vale o último comando,
            // o que devolve a resposta: um EXPLAIN de estudo antes dele não conta.
            let used = SQLText.used(ex.forbid, in: SQLText.split(code).last { !SQLText.isTxControl($0.text) }?.text ?? "")
            let verdict = compare(u, s, ex, prefix: "", names: ex.names, verifies: false, language: language)
            guard verdict.ok, !used.isEmpty else {
                var noted = verdict
                if verdict.ok { noted.note = otherNames(u.last, s.last, ex, language: language) }
                return noted
            }
            let list = used.map { "\"\($0)\"" }.joined(separator: language.t(" and ", " e "))
            return GuideVerdict(ok: false, reason: language.t(
                "The result is right, but the exercise asks for an answer without \(list).",
                "O resultado está certo, mas o exercício pede uma resposta sem \(list)."
            ), user: u, expected: verdict.expected)
        case .script:
            let u = try run(code + "\n;\n" + ex.verify)
            if let e = u.error {
                let inVerify = u.errorStatement.map { ex.verify.contains(String($0.sql.prefix(40))) } ?? false
                let msg = inVerify
                    ? language.t("Verification failed after your script: ", "A verificação falhou depois do seu script: ")
                    : language.t("Your script raised an error: ", "Seu script gerou um erro: ")
                return GuideVerdict(ok: false, reason: timeout(e, language) ?? msg + e.message, user: u)
            }
            let s = try run(ex.solution + "\n;\n" + ex.verify)
            if let e = s.error {
                return GuideVerdict(ok: false, reason: language.t("Error in reference solution: \(e.message)", "Erro na solução de referência: \(e.message)"), user: u)
            }
            var verdict = compare(u, s, ex, prefix: language.t("The database state after your script does not match what is expected. ", "O estado do banco depois do seu script não é o esperado. "), names: false, verifies: true, language: language)
            verdict.user = u.ofAnswer(code.utf16.count, keepingResults: true)
            return verdict
        case .plan:
            let target = ScriptRunner.trimSemicolon(ex.target.trimmingCharacters(in: .whitespacesAndNewlines))
            let u = try run(code + "\n;\nEXPLAIN (FORMAT JSON) " + target)
            if let e = u.error {
                return GuideVerdict(ok: false, reason: timeout(e, language) ?? language.t("Your script raised an error: \(e.message)", "Seu script gerou um erro: \(e.message)"), user: u)
            }
            guard let json = u.last?.rows.first?.first ?? nil, let plan = Plan(json: json) else {
                return GuideVerdict(ok: false, reason: language.t("Could not parse the execution plan.", "Não consegui ler o plano."), user: u)
            }
            let lines = plan.guideLines
            let hay = lines.joined(separator: "\n")
            let missing = ex.expect.filter { !hay.contains($0) }
            let forbidden = ex.forbid.filter { hay.contains($0) }
            if !missing.isEmpty || !forbidden.isEmpty {
                var parts: [String] = []
                if !missing.isEmpty {
                    parts.append(language.t("the plan should contain ", "o plano deveria conter ") + missing.map { planTerm($0, language) }.joined(separator: ", "))
                }
                if !forbidden.isEmpty {
                    parts.append(language.t("the plan should not contain ", "o plano não deveria conter ") + forbidden.map { planTerm($0, language) }.joined(separator: ", "))
                }
                let reason = language.t("Not yet: ", "Ainda não: ")
                    + parts.joined(separator: language.t(" and ", " e "))
                    + "."
                return GuideVerdict(ok: false, reason: reason, user: u, plan: plan, tail: .plan)
            }
            if ex.alsoResult {
                let ur = try run(code + "\n;\n" + target)
                let sr = try run(ex.solution + "\n;\n" + target)
                if let expected = sr.last {
                    let cmp = ResultCompare.compare(user: ur.last, expected: expected, ordered: ex.ordered, names: false, language: language)
                    if !cmp.ok { return GuideVerdict(ok: false, reason: cmp.reason, user: u, plan: plan, tail: .plan) }
                }
            }
            return GuideVerdict(ok: true, reason: "", user: u, plan: plan, tail: .plan)
        }
    }

    /// Um trecho procurado no plano, dito como o aluno o vê: "on lojas" e o índice entre colchetes só
    /// existem nas linhas de `guideLines`.
    static func planTerm(_ term: String, _ language: AppLanguage) -> String {
        if term.hasPrefix("on ") {
            let table = term.dropFirst(3)
            return language.t("a read of the table \"\(table)\"", "a leitura da tabela \"\(table)\"")
        }
        if term.hasSuffix("]"), let bracket = term.range(of: " [") {
            let node = term[..<bracket.lowerBound], index = term[bracket.upperBound...].dropLast()
            return language.t("\"\(node)\" on the index \"\(index)\"", "\"\(node)\" no índice \"\(index)\"")
        }
        return "\"\(term)\""
    }

    private static func compare(_ u: ScriptRun, _ s: ScriptRun, _ ex: GuideExercise, prefix: String, names: Bool,
                                verifies: Bool, language: AppLanguage) -> GuideVerdict {
        guard let expected = s.last else {
            return GuideVerdict(ok: false, reason: language.t(
                "The reference solution returned no rows (exercise bug).",
                "A solução de referência não retornou linhas (erro no exercício)."
            ), user: u)
        }
        let cmp = ResultCompare.compare(user: u.last, expected: expected, ordered: ex.ordered, names: names,
                                        source: verifies ? .verification : .answer, language: language)
        return GuideVerdict(ok: cmp.ok, reason: cmp.ok ? "" : prefix + cmp.reason, user: u, expected: expected, tail: verifies ? .verification : nil)
    }

    /// As colunas que o enunciado chama pelo nome e a resposta chamou de outro. Os valores estão
    /// certos: vira ressalva, não recusa.
    private static func otherNames(_ user: PGResult?, _ expected: PGResult?, _ ex: GuideExercise, language: AppLanguage) -> String? {
        guard let user, let expected else { return nil }
        let pairs = zip(expected.fields.map(\.name), user.fields.map(\.name)).filter { wanted, got in
            wanted != got && ex.task.contains("<code>\(wanted)</code>")
        }
        guard !pairs.isEmpty else { return nil }
        let list = pairs.map { language.t("\"\($0)\" instead of \"\($1)\"", "\"\($0)\" em vez de \"\($1)\"") }.joined(separator: ", ")
        return language.t("The values are right, but the prompt asks for other column names: \(list).",
                          "Os valores estão certos, mas o enunciado pede outros nomes de coluna: \(list).")
    }
}

extension Plan {
    /// Os nós no formato que os exercícios do guia procuram (sem as marcas de condição).
    public var guideLines: [String] {
        root.flattened.map { item in
            let p = item.node
            var s = p.nodeType + (p.displayName == p.nodeType ? "" : " / " + p.displayName)
            if let i = p.indexName { s += " [\(i)]" }
            if let r = p.relation { s += " on \(r)" }
            return s
        }
    }

    /// A árvore em texto, um nó por linha, cada filho recuado sob o pai.
    var outline: String {
        zip(root.flattened, guideLines).map { String(repeating: "  ", count: $0.depth) + $1 }.joined(separator: "\n")
    }
}
