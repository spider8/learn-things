import Foundation
import LearnCore

/// Um bloco de código de um capítulo. A linha de abertura diz o que fazer com ele, e linhas que
/// começam com `#| ` rodam mas não aparecem: preparam a pasta (um arquivo, uma variável) sem
/// distrair do que o exemplo mostra.
///
/// Cada exemplo roda numa pasta temporária própria, com os arquivos de exemplo do curso dentro.
public struct CodeExample: Sendable, Hashable {
    public enum Mode: Sendable, Hashable {
        /// Roda com o bash.
        case run
        /// Só para ler: saída de terminal, pedaço solto, sintaxe de outra ferramenta.
        case display
    }

    public let mode: Mode
    /// O que aparece na página.
    public let display: String
    /// O que vai para o bash, com as linhas escondidas.
    public let source: String
    /// Para cada linha de `source`, a linha de `display` de onde ela veio (contando do zero), ou
    /// nil para as escondidas.
    let shownLine: [Int?]
    public let language: String
    /// O exemplo termina com código diferente de 0 de propósito (`bash,falha`).
    public let fails: Bool
    /// Um trecho que a saída de erro precisa ter: `bash,erro:command not found`.
    public let expectedError: String?
    /// Quando o último comando visível é um pipeline: as etapas, para ver uma por uma.
    public let pipeline: PipelineTrace?

    /// O nome do script na pasta da rodada, e nas mensagens do bash.
    public static func fileName(_ language: AppLanguage) -> String {
        language == .pt ? "exemplo.sh" : "example.sh"
    }

    /// `info` é o que vem depois das crases: `bash`, `bash,falha`, `bash,erro:trecho`,
    /// `bash,ignore`, `text`.
    public init(info: String, body: String) {
        let tags = info.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        let lower = tags.map { $0.lowercased() }
        language = lower.first ?? ""
        expectedError = tags.first { $0.lowercased().hasPrefix("erro:") }.map { String($0.dropFirst(5)) }
        fails = lower.contains("falha")
        let isShell = language == "bash" || language == "sh"
        mode = isShell && !lower.contains("ignore") && !lower.contains("no_run") ? .run : .display

        let lines = body.components(separatedBy: "\n")
        guard isShell else {
            display = body
            source = body
            shownLine = []
            pipeline = nil
            return
        }
        display = lines.filter { !Self.isHidden($0) }.joined(separator: "\n")
        source = lines.map { line in
            guard Self.isHidden(line) else { return line }
            let trimmed = line.drop { $0 == " " || $0 == "\t" }
            return trimmed == "#|" ? "" : String(trimmed.dropFirst(3))
        }.joined(separator: "\n") + "\n"
        var shown: [Int?] = []
        var visible = 0
        for line in lines {
            shown.append(Self.isHidden(line) ? nil : visible)
            if !Self.isHidden(line) { visible += 1 }
        }
        shownLine = shown
        // As etapas saem do código que roda (o preâmbulo leva as linhas escondidas), mas só
        // quando o pipeline em si aparece na página.
        if mode == .run, let trace = PipelineTrace.find(in: source),
           PipelineTrace.find(in: display)?.stages == trace.stages {
            pipeline = trace
        } else {
            pipeline = nil
        }
    }

    public var runnable: Bool { mode == .run }

    /// O exemplo para o Rascunho: as linhas escondidas aparecem, porque lá não há o que esconder.
    public var editable: String { source }

    static func isHidden(_ line: String) -> Bool {
        let trimmed = line.drop { $0 == " " || $0 == "\t" }
        return trimmed == "#|" || trimmed.hasPrefix("#| ")
    }

    /// As mensagens do bash vistas como estão no bloco: a linha conta só as linhas visíveis, e o
    /// trecho apontado sai do código que aparece.
    public func localize(_ outcome: RunOutcome) -> RunOutcome {
        guard !shownLine.isEmpty else { return outcome }
        let diagnostics = outcome.diagnostics.map { d -> Diagnostic in
            guard let line = d.line, AppLanguage.allCases.contains(where: { d.file == Self.fileName($0) }), line >= 1, line <= shownLine.count,
                  let shown = shownLine[line - 1] else { return d }
            return Diagnostic(id: d.id, level: d.level, source: d.source, message: d.message, file: d.file,
                              line: shown + 1, column: d.column, code: d.code,
                              rendered: Diagnostic.snippet(display, line: shown + 1, column: d.column) ?? d.rendered)
        }
        return RunOutcome(diagnostics: diagnostics, process: outcome.process)
    }

    /// Os blocos cercados por crases de um texto em Markdown, na ordem.
    public static func all(in markdown: String) -> [CodeExample] {
        var out: [CodeExample] = []
        var open: (info: String, lines: [String])?
        for line in markdown.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if var block = open {
                if trimmed.hasPrefix("```") {
                    out.append(CodeExample(info: block.info, body: block.lines.joined(separator: "\n")))
                    open = nil
                } else {
                    block.lines.append(line)
                    open = block
                }
            } else if trimmed.hasPrefix("```") {
                open = (String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces), [])
            }
        }
        return out
    }
}
