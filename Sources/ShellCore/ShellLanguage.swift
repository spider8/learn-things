import CodeCore
import Foundation
import LearnCore

/// O curso de Shell para o motor comum: scripts `.sh`, testes num `tests.json` que roda o script
/// inteiro, o realce, o glossário das reclamações do bash e os avisos do ShellCheck.
public struct ShellLanguage: CodeLanguage {
    public init() {}

    public var format: CourseFormat {
        CourseFormat(course: .shell, fileExtension: "sh", testsFile: "tests.json", testsAreCode: false, parseTests: Self.parseTests)
    }

    public var editing: EditingStyle {
        EditingStyle(indent: "  ", lineComment: "#", openers: ["then", "do", "else", "in", "{", "(", "|"],
                     closers: ["fi", "done", "esac", "else", "elif"], splitsPairs: false, indentsByLevel: true)
    }

    public var codeTags: Set<String> { ["bash", "sh"] }

    /// O nome do script de um exemplo na pasta da rodada, e nas mensagens do bash.
    public func exampleFile(in language: AppLanguage) -> String { language.t("example.sh", "exemplo.sh") }

    public func highlight(_ code: String) -> [HighlightSpan] { Highlighter.shell(code) }

    public func kindLabel(_ kind: Exercise.Kind, in language: AppLanguage) -> String {
        switch kind {
        case .fix: language.t("Fix it", "Conserte")
        case .write: language.t("Write", "Escreva")
        case .predict: language.t("Predict", "Preveja")
        case .refactor: language.t("Refactor", "Refatore")
        }
    }

    public func heading(for diagnostic: Diagnostic, in language: AppLanguage) -> String {
        let place = diagnostic.line.map { "\(diagnostic.file ?? ""):\($0)" }
        switch diagnostic.source {
        case .checker: return "ShellCheck" + (diagnostic.line.map { language.t(" · line \($0)", " · linha \($0)") } ?? "")
        case .syntax: return place ?? language.t("syntax", "sintaxe")
        default: return place ?? "bash"
        }
    }

    public func glossary(for diagnostic: Diagnostic, in language: AppLanguage) -> GlossaryEntry? {
        if diagnostic.source != .checker, diagnostic.rendered.hasSuffix("^M") { return ErrorGlossary.entry(id: "crlf", in: language) }
        return ErrorGlossary.match(diagnostic.message, in: language)
    }

    public func glossary(inOutput stderr: String, in language: AppLanguage) -> [GlossaryEntry] {
        ErrorGlossary.matches(in: Diagnostic.showingCarriageReturns(stderr), language: language)
    }

    public func documentation(for diagnostic: Diagnostic) -> URL? {
        diagnostic.code.flatMap { URL(string: "https://www.shellcheck.net/wiki/\($0)") }
    }

    /// O bash vem com o macOS: sempre existe. A procura só lê a versão dele e acha o ShellCheck.
    public func findToolchain() async -> ToolchainSearch { .found(await ShellToolchain.detect()) }

    // MARK: Testes

    /// Cada teste do `tests.json` é uma execução do script: um nome e o que entra e sai.
    public static func parseTests(_ json: String) throws -> [TestCase] {
        struct Named: Decodable { let name: String }
        let data = Data(json.utf8)
        let names = try JSONDecoder().decode([Named].self, from: data)
        let programs = try JSONDecoder().decode([ProgramTest].self, from: data)
        return zip(names, programs).map { TestCase(title: $0.name, program: $1) }
    }

    // MARK: Exemplos

    /// Um bloco de código de capítulo: `bash` roda, `bash,falha` termina com código diferente de
    /// 0 de propósito, `bash,erro:trecho` precisa escrever o trecho na saída de erro,
    /// `bash,rastro:trecho` escreve lá o rastro do `set -x`, que não é erro, e
    /// `bash,ignore` e as outras linguagens só aparecem. Linhas que começam com `#| ` rodam mas não
    /// aparecem: preparam a pasta (um arquivo, uma variável) sem distrair do que o exemplo mostra.
    public func example(info: String, body: String) -> CodeExample {
        let tags = CodeExample.tags(info)
        let lower = tags.map { $0.lowercased() }
        let language = lower.first ?? ""
        guard language == "bash" || language == "sh" else { return .displayOnly(info: info, language: language, body: body) }
        let mode: CodeExample.Mode = lower.contains("ignore") || lower.contains("no_run") ? .display : .run
        let lines = body.components(separatedBy: "\n")
        let display = lines.filter { !Self.isHidden($0) }.joined(separator: "\n")
        let source = lines.map { line in
            guard Self.isHidden(line) else { return line }
            let trimmed = line.drop { $0 == " " || $0 == "\t" }
            return trimmed == "#|" ? "" : String(trimmed.dropFirst(3))
        }.joined(separator: "\n") + "\n"
        // As etapas saem do código que roda (o preâmbulo leva as linhas escondidas), mas só
        // quando o pipeline em si aparece na página.
        var pipeline: PipelineTrace?
        if mode == .run, let trace = PipelineTrace.find(in: source), PipelineTrace.find(in: display)?.stages == trace.stages {
            pipeline = trace
        }
        return CodeExample(
            mode: mode,
            info: info,
            language: language,
            display: display,
            source: source,
            fails: lower.contains("falha"),
            expectedError: tags.first { $0.lowercased().hasPrefix("erro:") }.map { String($0.dropFirst(5)) },
            pipeline: pipeline,
            shownLine: CodeExample.visibleLines(lines, hidden: Self.isHidden)
        )
    }

    static func isHidden(_ line: String) -> Bool {
        let trimmed = line.drop { $0 == " " || $0 == "\t" }
        return trimmed == "#|" || trimmed.hasPrefix("#| ")
    }

    /// As mensagens do bash vistas como estão no bloco: a linha conta só as linhas visíveis, e o
    /// trecho apontado sai do código que aparece.
    static func localize(_ outcome: RunOutcome, of example: CodeExample) -> RunOutcome {
        let shownLine = example.shownLine
        guard !shownLine.isEmpty else { return outcome }
        let files = Set(AppLanguage.allCases.map { ShellLanguage().exampleFile(in: $0) })
        let diagnostics = outcome.diagnostics.map { d -> Diagnostic in
            guard let line = d.line, let file = d.file, files.contains(file), line >= 1, line <= shownLine.count,
                  let shown = shownLine[line - 1] else { return d }
            return d.moved(line: shown + 1, column: d.column,
                           rendered: Diagnostic.snippet(example.display, line: shown + 1, column: d.column, counting: .terminal))
        }
        return RunOutcome(diagnostics: diagnostics, process: outcome.process)
    }
}
