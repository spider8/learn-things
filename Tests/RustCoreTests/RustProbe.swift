import CodeCore
import RustCore
import Testing

/// A program that checks what a figure shows, with the course's own rustc.
enum RustProbe {
    /// What the program writes. Fails if it doesn't compile or stops midway.
    static func output(_ code: String) async throws -> String { try await process(code).stdout }

    /// Both outputs, standard and error.
    static func process(_ code: String) async throws -> ProcessResult {
        let outcome = await RustRunner(toolchain: toolchain!).run(code)
        let process = try #require(outcome.process, "did not compile: \(outcome.errors.map(\.rendered).joined(separator: "\n"))")
        #expect(process.status == 0 && !process.timedOut, "\(process.stderr)")
        return process
    }

    static func lines(_ code: String) async throws -> [String] {
        try await output(code).split(separator: "\n").map(String.init)
    }

    /// The code and line of the first error.
    static func error(_ code: String) async throws -> (code: String?, line: Int?, message: String) {
        let outcome = await RustRunner(toolchain: toolchain!).run(code)
        let error = try #require(outcome.errors.first, "compilou")
        return (error.code, error.line, error.message)
    }
}
