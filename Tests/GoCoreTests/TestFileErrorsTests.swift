import CodeCore
import LearnCore
import Testing
@testable import GoCore

/// O código do aluno compila, e quem não compila é o arquivo de testes, que ele não vê.
@Suite(.enabled(if: toolchain != nil)) struct TestFileErrors {
    @Test func aKeyOfAnotherTypeIsNotReportedAsTheStudentsError() async throws {
        let course = try GoLanguage().loadCourse(.pt)
        let exercise = try #require(course.exercise(id: "chave-composta"))
        let code = """
            package main

            type Posicao struct{ Linha, Coluna int }
            type Tabuleiro map[Posicao]string

            func Marcar(t Tabuleiro, linha, coluna int, jogada string) {
            \tt[Posicao{linha, coluna}] = jogada
            }
            """
        let outcome = await GoRunner(toolchain: toolchain!, language: .pt).test(exercise, code: code, course: course)
        guard case .compileFailed(let diagnostics) = outcome else { Issue.record("devia falhar: \(outcome)"); return }
        #expect(!diagnostics.isEmpty)
        #expect(diagnostics.allSatisfy { $0.source == .tests })
    }

    /// `int | float64 | string` compila com os testes de números e de textos. Quem a recusa é um tipo que o enunciado
    /// promete e a lista não tem, e a mensagem diz qual falta. Por não compilar, não cabe em `WrongAnswers`.
    @Test(arguments: [("maior-generico", "cmp.Ordered", "int | float64 | string"), ("menor-e-maior", "~int | ~float64", "int | float64")])
    func aConstraintThatListsOnlySomeTypesIsRefused(_ id: String, _ constraint: String, _ list: String) async throws {
        for language in AppLanguage.allCases {
            let course = try GoLanguage().loadCourse(language)
            let exercise = try #require(course.exercise(id: id))
            let code = exercise.solution.replacing(constraint, with: list).replacing("import \"cmp\"\n", with: "")
            #expect(code != exercise.solution)
            let outcome = await GoRunner(toolchain: toolchain!, language: language).test(exercise, code: code, course: course)
            guard case .compileFailed(let diagnostics) = outcome else { Issue.record("\(language) \(id) devia falhar: \(outcome)"); continue }
            #expect(diagnostics.allSatisfy { $0.source == .tests && $0.message.contains("does not satisfy") })
        }
    }
}
