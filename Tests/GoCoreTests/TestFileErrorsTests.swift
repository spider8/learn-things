import CodeCore
import LearnCore
import Testing
@testable import GoCore

/// The learner's code compiles, and what doesn't is the test file, which they don't see.
@Suite(.enabled(if: toolchain != nil)) struct TestFileErrors {
    @Test func aKeyOfAnotherTypeIsNotReportedAsTheStudentsError() async throws {
        let course = try GoLanguage().loadCourse(.pt)
        let exercise = try #require(course.exercise(id: "chave-composta"))
        let code = """
            package main

            type Position struct{ Row, Column int }
            type Board map[Position]string

            func Mark(b Board, row, column int, move string) {
            \tb[Position{row, column}] = move
            }
            """
        let outcome = await GoRunner(toolchain: toolchain!, language: .pt).test(exercise, code: code, course: course)
        guard case .compileFailed(let diagnostics) = outcome else { Issue.record("devia falhar: \(outcome)"); return }
        #expect(!diagnostics.isEmpty)
        #expect(diagnostics.allSatisfy { $0.source == .tests })
    }

    /// `int | float64 | string` compiles with the number and string tests. What refuses it is a
    /// type the statement promises and the list lacks, and the message says which one is missing.
    /// Since it doesn't compile, it doesn't fit in `WrongAnswers`.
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
