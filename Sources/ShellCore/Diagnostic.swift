import Foundation
import LearnCore

/// Uma mensagem sobre o script: um erro de sintaxe do `bash -n`, uma reclamação do bash durante
/// a execução (`conta.sh: line 4: x: command not found`) ou um aviso do ShellCheck.
public struct Diagnostic: Sendable, Hashable, Identifiable {
    public enum Level: String, Sendable, Hashable {
        /// O bash não aceita o script (sintaxe) ou reclamou ao rodar.
        case error
        /// O ShellCheck achou algo suspeito; o script roda assim mesmo.
        case warning
    }

    public enum Source: String, Sendable, Hashable {
        /// `bash -n`: o script nem começa a rodar.
        case syntax
        /// O bash reclamou no meio da execução; o script pode ter continuado.
        case runtime
        case shellcheck
    }

    public let id: Int
    public let level: Level
    public let source: Source
    public let message: String
    public let file: String?
    public let line: Int?
    public let column: Int?
    /// `SC2086`, nos avisos do ShellCheck.
    public let code: String?
    /// A linha do código com uma marca embaixo da coluna, quando se sabe; senão, a mensagem.
    public let rendered: String

    public init(id: Int, level: Level, source: Source, message: String, file: String?, line: Int?, column: Int?,
                code: String? = nil, rendered: String) {
        self.id = id
        self.level = level
        self.source = source
        self.message = message
        self.file = file
        self.line = line
        self.column = column
        self.code = code
        self.rendered = rendered
    }

    /// A explicação curta, se a mensagem é uma das conhecidas.
    public func glossary(in language: AppLanguage) -> ErrorGlossary.Entry? { ErrorGlossary.match(message, in: language) }

    /// A linha, se a mensagem cai no arquivo indicado.
    public func line(in file: String) -> Int? {
        self.file == file ? line : nil
    }

    /// As reclamações do bash que citam uma linha do script: `conta.sh: line 4: …`. O bash repete
    /// a linha de um erro de sintaxe numa segunda mensagem (`` conta.sh: line 4: `fi' ``), que sai
    /// daqui: o trecho desenhado já mostra a linha.
    public static func parseBash(_ stderr: String, file: String, source: String?, origin: Source) -> [Diagnostic] {
        var out: [Diagnostic] = []
        let escaped = NSRegularExpression.escapedPattern(for: file)
        let pattern = try! NSRegularExpression(pattern: "^(?:\\S*/)?\(escaped): line (\\d+): (.*)$")
        for raw in stderr.components(separatedBy: "\n") {
            let ns = raw as NSString
            guard let m = pattern.firstMatch(in: raw, range: NSRange(location: 0, length: ns.length)) else { continue }
            let line = Int(ns.substring(with: m.range(at: 1))) ?? 0
            let message = ns.substring(with: m.range(at: 2))
            if message.hasPrefix("`"), message.hasSuffix("'"), out.last?.line == line { continue }
            out.append(Diagnostic(id: out.count, level: .error, source: origin, message: message, file: file, line: line,
                                  column: nil, rendered: snippet(source, line: line, column: nil) ?? message))
        }
        return out
    }

    /// A saída do `shellcheck -f gcc`: `script.sh:3:6: note: Double quote to prevent globbing… [SC2086]`.
    public static func parseShellCheck(_ output: String, file: String, source: String?) -> [Diagnostic] {
        var out: [Diagnostic] = []
        for raw in output.components(separatedBy: "\n") {
            guard let m = raw.firstMatch(of: /^(?:.*\/)?([^\/:]+):(\d+):(\d+): (\w+): (.*?)(?: \[(SC\d+)\])?$/),
                  String(m.output.1) == file else { continue }
            let line = Int(m.output.2) ?? 0
            let column = Int(m.output.3)
            out.append(Diagnostic(id: out.count, level: .warning, source: .shellcheck, message: String(m.output.5),
                                  file: file, line: line, column: column, code: m.output.6.map(String.init),
                                  rendered: snippet(source, line: line, column: column) ?? String(m.output.5)))
        }
        return out
    }

    /// `  6 │ 	echo $x` e, embaixo, um `^` na coluna. Tabulações viram quatro espaços nas duas
    /// linhas, para a marca cair no lugar certo. O ShellCheck conta a tabulação como 8 colunas.
    static func snippet(_ source: String?, line: Int, column: Int?) -> String? {
        guard let source else { return nil }
        let lines = source.components(separatedBy: "\n")
        guard line >= 1, line <= lines.count else { return nil }
        let text = lines[line - 1]
        let number = String(line)
        let gutter = String(repeating: " ", count: number.count)
        var out = "\(number) │ \(text.replacingOccurrences(of: "\t", with: "    "))"
        if let column, column >= 1 {
            var offset = 0
            var counted = 1
            for c in text {
                if counted >= column { break }
                counted += c == "\t" ? 8 - ((counted - 1) % 8) : 1
                offset += c == "\t" ? 4 : 1
            }
            out += "\n\(gutter) │ " + String(repeating: " ", count: offset) + "^"
        }
        return out
    }
}
