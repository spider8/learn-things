import Testing
@testable import CodeCore

/// The test file, which the learner didn't write and doesn't open.
struct TestFileTests {
    private func diagnostic(_ id: Int, _ level: Diagnostic.Level, _ file: String?) -> Diagnostic {
        Diagnostic(id: id, level: level, message: "m\(id)", file: file, line: 1)
    }

    @Test func errorsInTheTestsAreMarkedWhenTheStudentsFileCompiles() {
        let out = Diagnostic.ofExercise([diagnostic(0, .warning, "a.rs"), diagnostic(1, .error, "testes.rs"), diagnostic(2, .warning, "testes.rs")],
                                        testFiles: ["testes.rs"])
        #expect(out.map(\.id) == [0, 1])
        #expect(out.map(\.source) == [.compiler, .tests])
    }

    @Test func errorsInTheStudentsFileComeAlone() {
        let out = Diagnostic.ofExercise([diagnostic(0, .error, "testes.rs"), diagnostic(1, .error, "a.rs")], testFiles: ["testes.rs"])
        #expect(out == [diagnostic(1, .error, "a.rs")])
        // An error with no file (the linker failed) is also something the learner needs to see.
        #expect(Diagnostic.ofExercise([diagnostic(0, .error, "testes.rs"), diagnostic(1, .error, nil)], testFiles: ["testes.rs"]).map(\.id) == [1])
    }

    private func exercise(_ tests: String) -> Exercise {
        Exercise(id: "e", chapter: "c", language: .pt, fileName: "a.rs", title: "", concept: "", kind: .write, summary: "", hints: [], starter: "",
                 solution: "", testSource: tests, tests: [], forbidden: [], prediction: nil, data: [], options: [:])
    }

    @Test func theCodeOfATest() throws {
        let rust = exercise("""
            use super::*;

            /// O menor
            #[test]
            fn menor_de_tres() {
                if true {
                    assert_eq!(menor(&[3, 9, 2]), Some(2));
                }
            }

            /// Vazia
            #[test]
            #[should_panic]
            fn menor() {
                menor(&[]);
            }
            """)
        let first = try #require(rust.testCode(of: TestCase(title: "O menor", function: "menor_de_tres")))
        #expect(first.numbered(marking: 7) == """
              5 │ fn menor_de_tres() {
              6 │     if true {
            ▸ 7 │         assert_eq!(menor(&[3, 9, 2]), Some(2));
              8 │     }
              9 │ }
            """)
        let second = try #require(rust.testCode(of: TestCase(title: "Vazia", function: "menor")))
        #expect(second.firstLine == 13)
        #expect(second.lines.first == "#[should_panic]")
        #expect(rust.testCode(of: TestCase(title: "?", function: "outro")) == nil)
    }
}
