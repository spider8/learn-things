import CodeCore
import Foundation
import LearnCore

/// O curso de Rust para o motor comum: arquivos `.rs`, testes num módulo `tests.rs`, o realce
/// e o glossário de erros do rustc.
public struct RustLanguage: CodeLanguage {
    public init() {}

    public var format: CourseFormat {
        CourseFormat(course: .rust, fileExtension: "rs", testsFile: "tests.rs", testsAreCode: true,
                     parseTests: Self.parseTests,
                     sample: { text in RustLanguage().examples(in: text).first { $0.info == "rust,playground" }?.source })
    }

    public var editing: EditingStyle {
        EditingStyle(indent: "    ", lineComment: "//", openers: ["{", "(", "["], splitsPairs: true)
    }

    public var codeTags: Set<String> { ["rust"] }

    public func exampleFile(in language: AppLanguage) -> String { "main.rs" }

    public func highlight(_ code: String) -> [HighlightSpan] { Highlighter.rust(code) }

    public func kindLabel(_ kind: Exercise.Kind, in language: AppLanguage) -> String {
        switch kind {
        case .fix: language.t("Make it compile", "Faça compilar")
        case .write: language.t("Implement", "Implemente")
        case .predict: language.t("Predict", "Preveja")
        case .refactor: language.t("Refactor", "Refatore")
        }
    }

    public func heading(for diagnostic: Diagnostic, in language: AppLanguage) -> String {
        switch diagnostic.level {
        // Em inglês, as mesmas palavras que o rustc escreve no terminal.
        case .error: diagnostic.code.map { language.t("error[\($0)]", "erro[\($0)]") } ?? language.t("error", "erro")
        case .warning: language.t("warning", "aviso")
        case .note: language.t("note", "nota")
        case .help: language.t("help", "ajuda")
        case .other: "rustc"
        }
    }

    public func glossary(for diagnostic: Diagnostic, in language: AppLanguage) -> GlossaryEntry? {
        ErrorGlossary.entry(diagnostic.code, in: language).map { GlossaryEntry(id: $0.code, title: $0.title, text: $0.text) }
    }

    public func findToolchain() async -> ToolchainSearch {
        if let found = await RustToolchain.locate() { .found(found) } else { .missing(outdated: nil) }
    }

    // MARK: Testes

    /// Os `#[test]` de um módulo de testes, com o comentário `///` logo acima como título.
    public static func parseTests(_ tests: String) -> [TestCase] {
        var out: [TestCase] = []
        var doc: [String] = []
        var sawTestAttribute = false
        for raw in tests.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("///") {
                doc.append(line.dropFirst(3).trimmingCharacters(in: .whitespaces))
            } else if line.hasPrefix("#[test]") {
                sawTestAttribute = true
            } else if line.hasPrefix("#[") {
                continue
            } else if sawTestAttribute, let match = line.firstMatch(of: /^fn\s+([A-Za-z_][A-Za-z0-9_]*)/) {
                let name = String(match.output.1)
                let title = doc.isEmpty ? name.replacingOccurrences(of: "_", with: " ") : doc.joined(separator: " ")
                out.append(TestCase(title: title, function: name))
                doc = []
                sawTestAttribute = false
            } else if !line.isEmpty {
                doc = []
                sawTestAttribute = false
            }
        }
        return out
    }

    /// O módulo de testes, pelo idioma do exercício: `tests.rs` ou `testes.rs`.
    public static func testModule(_ exercise: Exercise) -> String { exercise.language.t("tests", "testes") }

    public func testFile(for exercise: Exercise) -> String? { Self.testModule(exercise) + ".rs" }

    // MARK: Exemplos

    /// Um programa que começa com `// rustc --test` é uma suíte de testes, compilada com
    /// `rustc --test`, e não um programa com `fn main`.
    public static func usesTestHarness(_ code: String) -> Bool {
        code.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).first == "// rustc --test"
    }

    /// Um bloco de código de capítulo, como no livro do Rust: `rust` roda, `compile_fail` (ou um
    /// código de erro como `E0382`) mostra o erro, `should_panic` espera um pânico, `ignore` e
    /// outras linguagens só aparecem. Linhas com `# ` na frente compilam, mas não aparecem; sem
    /// `fn main`, o bloco vira o corpo de uma.
    public func example(info: String, body: String) -> CodeExample {
        let tags = CodeExample.tags(info).map { $0.lowercased() }
        let language = tags.first ?? ""
        let isRust = language == "rust" || language.isEmpty && tags.contains("compile_fail")
        guard isRust else { return .displayOnly(info: info, language: language, body: body) }
        let mode: CodeExample.Mode = if tags.contains("ignore") || tags.contains("no_run") {
            .display
        } else if tags.contains("compile_fail") || tags.contains(where: { $0.hasPrefix("e0") }) {
            .compileFail
        } else {
            .run
        }
        let lines = body.components(separatedBy: "\n")
        let code = lines.map { line -> String in
            let trimmed = line.drop { $0 == " " }
            if trimmed == "#" { return "" }
            if trimmed.hasPrefix("# ") { return String(line.prefix(line.count - trimmed.count)) + trimmed.dropFirst(2) }
            return line
        }.joined(separator: "\n")
        return CodeExample(
            mode: mode,
            info: info,
            language: language,
            display: lines.filter { !Self.isHidden($0) }.joined(separator: "\n"),
            source: Self.usesTestHarness(code) || code.contains("fn main") ? code + "\n" : "fn main() {\n" + code + "\n}\n",
            panics: tags.contains("should_panic"),
            warns: tags.contains("aviso"),
            expectedError: tags.first { $0.hasPrefix("e0") }?.uppercased()
        )
    }

    static func isHidden(_ line: String) -> Bool {
        let trimmed = line.drop { $0 == " " }
        return trimmed == "#" || trimmed.hasPrefix("# ")
    }
}
