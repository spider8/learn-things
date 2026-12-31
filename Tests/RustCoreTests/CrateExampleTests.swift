import CodeCore
import Foundation
import LearnCore
import Testing
@testable import RustCore

/// The chapter examples that need a crate, compiled the way the text tells the learner to: copied to
/// the Playground, with Cargo and the chapter's own dependency lines. Cargo downloads the crates the
/// first time, so these only run with `CRATES=1`.
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["CRATES"] != nil && toolchain?.cargo != nil))
struct CrateExamples {
    struct Crate: Sendable, CustomTestStringConvertible {
        let chapter: String
        let marker: String
        let missing: Set<String>
        let output: @Sendable (AppLanguage) -> String
        var testDescription: String { marker }
    }

    static let crates = [
        Crate(chapter: "arquivos-json", marker: "use serde::", missing: ["E0432", "E0433"]) { _ in
            #"{"name":"Ana","points":42} -> User { name: "Ana", points: 42 }"# + "\n"
        },
        Crate(chapter: "async-tokio", marker: "use tokio::", missing: ["E0433", "E0752"]) {
            $0.t("A finished in 120 ms\nB finished in 80 ms\n", "A terminou em 120 ms\nB terminou em 80 ms\n")
        },
    ]

    @Test(arguments: crates, AppLanguage.allCases)
    func theExampleRunsWithTheChaptersDependencies(_ crate: Crate, _ language: AppLanguage) async throws {
        let text = try chapter(crate.chapter, language)
        let dependencies = Self.dependencies(in: text)
        #expect(!dependencies.isEmpty)
        var workspace = PlaygroundWorkspace.single(try code(crate, in: text), engine: .cargo)
        let manifest = try #require(workspace.files.firstIndex { $0.name == "Cargo.toml" })
        workspace.files[manifest].content += dependencies.joined(separator: "\n") + "\n"

        let outcome = await RustRunner(toolchain: toolchain!, language: language).runProject(workspace)
        #expect(outcome.diagnostics.isEmpty, "\(outcome.diagnostics.map(\.rendered))")
        #expect(outcome.process?.stdout == crate.output(language))
    }

    /// What the text says the compiler answers when the dependency is missing.
    @Test(arguments: crates, AppLanguage.allCases)
    func withoutTheDependencyTheErrorsAreTheOnesInTheText(_ crate: Crate, _ language: AppLanguage) async throws {
        let text = try chapter(crate.chapter, language)
        let workspace = PlaygroundWorkspace.single(try code(crate, in: text), engine: .cargo)
        let outcome = await RustRunner(toolchain: toolchain!, language: language).runProject(workspace)
        #expect(Set(outcome.errors.compactMap(\.code)) == crate.missing, "\(outcome.errors.map(\.rendered))")
        for code in crate.missing { #expect(text.contains(code)) }
    }

    private func chapter(_ id: String, _ language: AppLanguage) throws -> String {
        try String(contentsOf: LearnResources.content(.rust, language).appending(path: "chapters/\(id).md"), encoding: .utf8)
    }

    private func code(_ crate: Crate, in text: String) throws -> String {
        let blocks = text.components(separatedBy: "```rust,ignore\n").dropFirst().compactMap { $0.components(separatedBy: "\n```").first }
        return RustLanguage().example(info: "rust,ignore", body: try #require(blocks.first { $0.contains(crate.marker) })).editable
    }

    /// The `name = …` lines, whether in a block of their own or in the middle of a sentence.
    static func dependencies(in text: String) -> [String] {
        text.matches(of: /(?m)(?:^|`)((?:serde|serde_json|tokio) = (?:"[^"]*"|\{[^}]*\}))/).map { String($0.1) }
    }
}
