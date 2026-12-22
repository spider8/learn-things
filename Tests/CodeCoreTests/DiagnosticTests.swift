import Testing
@testable import CodeCore

/// Um bloco sem fechar é percebido depois do fim do código do aluno, numa linha que ele não tem.
struct LinesTheStudentHas {
    @Test func rustErrorInTheAddedTestLine() {
        let code = "fn main( {\n    let x =\n}\n"
        let rendered = """
            error: this file contains an unclosed delimiter
             --> a.rs:4:48
              |
            1 | fn main( {
              |        - unclosed delimiter
            ...
            4 | #[cfg(test)] #[path = "testes.rs"] mod testes;
              |                                               ^
            """
        let moved = Diagnostic(id: 0, level: .error, message: "x", file: "a.rs", line: 4, column: 48, rendered: rendered)
            .within(code, file: "a.rs")
        #expect(moved.line == 3)
        #expect(moved.column == 2)
        #expect(moved.rendered == """
            error: this file contains an unclosed delimiter
             --> a.rs:3:2
              |
            1 | fn main( {
              |        - unclosed delimiter
            ...
            3 | }
              |  ^
            """)
    }

    @Test func blankLinesAtTheEndDoNotCount() {
        let error = Diagnostic(id: 0, level: .error, message: "unexpected end of file", file: "a.sh", line: 5, rendered: "unexpected end of file")
        #expect(error.within("if true; then\n  echo a\n\n\n", file: "a.sh").line == 2)
    }

    @Test func linesTheStudentWroteStay() {
        let error = Diagnostic(id: 0, level: .error, message: "x", file: "a.sh", line: 2, rendered: "2 │ fi")
        #expect(error.within("echo\nfi\n", file: "a.sh") == error)
        #expect(error.within("echo\n", file: "b.sh") == error)
        #expect(error.within("", file: "a.sh") == error)
    }
}
