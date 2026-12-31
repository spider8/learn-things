import CodeCore
import Testing
@testable import RustCore

/// The learner's code compiles, and what doesn't is the test file, which they don't see.
@Suite(.enabled(if: toolchain != nil)) struct TestFileErrors {
    @Test func aMissingImplementationIsNotReportedAsTheStudentsError() async throws {
        let exercise = try #require(try RustLanguage().loadCourse(.pt).exercise(id: "converter-erro"))
        let code = """
            use std::num::ParseIntError;
            #[derive(Debug)]
            enum AgeError { NotANumber(ParseIntError), Impossible(i32) }
            fn parse_age(text: &str) -> Result<i32, AgeError> {
                let age = text.trim().parse::<i32>().map_err(AgeError::NotANumber)?;
                if !(0..=150).contains(&age) { return Err(AgeError::Impossible(age)); }
                Ok(age)
            }
            fn main() {}
            """
        let outcome = await RustRunner(toolchain: toolchain!, language: .pt).test(exercise, code: code, course: try RustLanguage().loadCourse(.pt))
        guard case .compileFailed(let diagnostics) = outcome else { Issue.record("devia falhar: \(outcome)"); return }
        let errors = diagnostics.filter { $0.level == .error }
        #expect(!errors.isEmpty)
        #expect(errors.allSatisfy { $0.source == .tests && $0.file == "tests.rs" })
    }
}
