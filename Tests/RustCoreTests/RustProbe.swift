import CodeCore
import RustCore
import Testing

/// Um programa que confere o que uma figura mostra, pelo mesmo rustc do curso.
enum RustProbe {
    /// O que o programa escreve. Falha se ele não compila ou para no meio.
    static func output(_ code: String) async throws -> String { try await process(code).stdout }

    /// As duas saídas, a comum e a de erro.
    static func process(_ code: String) async throws -> ProcessResult {
        let outcome = await RustRunner(toolchain: toolchain!).run(code)
        let process = try #require(outcome.process, "não compilou: \(outcome.errors.map(\.rendered).joined(separator: "\n"))")
        #expect(process.status == 0 && !process.timedOut, "\(process.stderr)")
        return process
    }

    static func lines(_ code: String) async throws -> [String] {
        try await output(code).split(separator: "\n").map(String.init)
    }

    /// O código e a linha do primeiro erro.
    static func error(_ code: String) async throws -> (code: String?, line: Int?, message: String) {
        let outcome = await RustRunner(toolchain: toolchain!).run(code)
        let error = try #require(outcome.errors.first, "compilou")
        return (error.code, error.line, error.message)
    }
}
