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

    /// O erro está numa linha do aluno, mas o desenho segue até a que o app acrescentou.
    @Test func aCommentThatNeverEnds() {
        let rendered = """
            error[E0758]: unterminated block comment
             --> a.rs:2:1
              |
            2 | / /* fim
            3 | | #[cfg(test)] mod testes;
              | |_________________________^
            """
        let error = Diagnostic(id: 0, level: .error, message: "x", file: "a.rs", line: 2, column: 1, rendered: rendered)
            .within("fn main() {}\n/* fim\n", file: "a.rs")
        #expect(error.line == 2)
        #expect(error.column == 1)
        #expect(error.rendered == """
            error[E0758]: unterminated block comment
             --> a.rs:2:1
              |
            2 | / /* fim
              | |_______^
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
