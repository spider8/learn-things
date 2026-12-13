import Foundation
import LearnCore

/// Uma mensagem do compilador ou do `go vet`, lida da saída de texto do `go`:
/// `./dobro.go:6:2: declared and not used: x`.
public struct Diagnostic: Sendable, Hashable, Identifiable {
    public enum Level: String, Sendable, Hashable {
        /// Não compila.
        case error
        /// O `go vet` achou algo suspeito. Num exercício o `go test` também recusa o código; no
        /// Rascunho o programa roda assim mesmo.
        case warning
    }

    public enum Source: String, Sendable, Hashable {
        case compiler, vet
    }

    public let id: Int
    public let level: Level
    public let source: Source
    /// A mensagem como o Go escreveu, com as linhas de continuação (`have (int)`, `want ()`).
    public let message: String
    public let file: String?
    public let line: Int?
    public let column: Int?
    /// A linha do código com uma marca embaixo da coluna, quando o arquivo é conhecido; senão,
    /// a linha de saída original.
    public let rendered: String

    /// A explicação curta, se a mensagem é uma das conhecidas.
    public func glossary(in language: AppLanguage) -> ErrorGlossary.Entry? { ErrorGlossary.match(message, in: language) }

    /// A linha, se a mensagem cai no arquivo indicado.
    public func line(in file: String) -> Int? {
        self.file == file ? line : nil
    }

    /// Lê a saída de erro do `go build`, do `go test -c` ou do `go vet`. `sources` dá o texto de
    /// cada arquivo, para desenhar a linha apontada. Linhas que não são mensagens (o `go`
    /// reclamando do módulo, por exemplo) viram um erro com o texto cru.
    public static func parse(_ output: String, sources: [String: String] = [:], vetIsWarning: Bool = false) -> [Diagnostic] {
        struct Pending {
            var source: Source
            var message: String
            var file: String
            var line: Int
            var column: Int?
        }
        var pending: [Pending] = []
        var loose: [String] = []
        var inVet = false
        for raw in output.components(separatedBy: "\n") {
            let line = raw.trimmingCharacters(in: CharacterSet(charactersIn: "\r"))
            if line.isEmpty { continue }
            // `# exercicio [exercicio.test]` abre a compilação; `# [exercicio]`, o vet.
            if line.hasPrefix("# ") {
                inVet = line.hasPrefix("# [")
                continue
            }
            if let match = line.firstMatch(of: /^(?:\.\/)?([^\s:]+\.go):(\d+)(?::(\d+))?: (.*)$/) {
                pending.append(Pending(source: inVet || vetIsWarning || line.contains(": vet: ") ? .vet : .compiler,
                                       message: String(match.output.4),
                                       file: String(match.output.1),
                                       line: Int(match.output.2) ?? 0,
                                       column: match.output.3.flatMap { Int($0) }))
                continue
            }
            // `have (int)` e `want (string)` continuam a mensagem de cima.
            if line.hasPrefix("\t"), !pending.isEmpty {
                pending[pending.count - 1].message += "\n" + line.trimmingCharacters(in: .whitespaces)
                continue
            }
            // Ruído que repete o que as mensagens já dizem.
            if line.hasPrefix("FAIL") || line.hasPrefix("exit status") || line.hasSuffix(": too many errors") { continue }
            loose.append(line)
        }

        var out: [Diagnostic] = []
        for item in pending {
            // O vet às vezes prefixa "vet: " na mensagem.
            let message = item.message.hasPrefix("vet: ") ? String(item.message.dropFirst(5)) : item.message
            out.append(Diagnostic(
                id: out.count,
                level: item.source == .vet && vetIsWarning ? .warning : .error,
                source: item.source,
                message: message,
                file: item.file,
                line: item.line,
                column: item.column,
                rendered: snippet(sources[item.file], line: item.line, column: item.column)
                    ?? "\(item.file):\(item.line)\(item.column.map { ":\($0)" } ?? ""): \(message)"
            ))
        }
        let text = loose.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.isEmpty {
            out.append(Diagnostic(id: out.count, level: .error, source: .compiler,
                                  message: text.split(separator: "\n").first.map(String.init) ?? text,
                                  file: nil, line: nil, column: nil, rendered: text))
        }
        return out
    }

    /// `  6 │ 	x := 3` e, embaixo, um `^` na coluna. Tabulações viram quatro espaços nas duas
    /// linhas, para a marca cair no lugar certo.
    static func snippet(_ source: String?, line: Int, column: Int?) -> String? {
        guard let source else { return nil }
        let lines = source.components(separatedBy: "\n")
        guard line >= 1, line <= lines.count else { return nil }
        let text = lines[line - 1]
        let number = String(line)
        let gutter = String(repeating: " ", count: number.count)
        let shown = text.replacingOccurrences(of: "\t", with: "    ")
        var out = "\(number) │ \(shown)"
        if let column, column >= 1 {
            // A coluna do Go conta bytes; as letras antes dela dão a posição na tela.
            let prefix = String(decoding: Array(text.utf8).prefix(column - 1), as: UTF8.self)
            let offset = prefix.reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
            out += "\n\(gutter) │ " + String(repeating: " ", count: offset) + "^"
        }
        return out
    }
}
