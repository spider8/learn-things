import CodeCore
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
}
