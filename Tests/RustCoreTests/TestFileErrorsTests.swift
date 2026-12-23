import CodeCore
import Testing
@testable import RustCore

/// O código do aluno compila, e quem não compila é o arquivo de testes, que ele não vê.
@Suite(.enabled(if: toolchain != nil)) struct TestFileErrors {
    @Test func aMissingImplementationIsNotReportedAsTheStudentsError() async throws {
        let exercise = try #require(try RustLanguage().loadCourse(.pt).exercise(id: "converter-erro"))
        let code = """
            use std::num::ParseIntError;
            #[derive(Debug)]
            enum ErroDeIdade { NaoNumero(ParseIntError), Impossivel(i32) }
            fn ler_idade(texto: &str) -> Result<i32, ErroDeIdade> {
                let idade = texto.trim().parse::<i32>().map_err(ErroDeIdade::NaoNumero)?;
                if !(0..=150).contains(&idade) { return Err(ErroDeIdade::Impossivel(idade)); }
                Ok(idade)
            }
            fn main() {}
            """
        let outcome = await RustRunner(toolchain: toolchain!, language: .pt).test(exercise, code: code, course: try RustLanguage().loadCourse(.pt))
        guard case .compileFailed(let diagnostics) = outcome else { Issue.record("devia falhar: \(outcome)"); return }
        let errors = diagnostics.filter { $0.level == .error }
        #expect(!errors.isEmpty)
        #expect(errors.allSatisfy { $0.source == .tests && $0.file == "testes.rs" })
    }
}
