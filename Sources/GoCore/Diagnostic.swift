import CodeCore
import Foundation
import LearnCore

/// As mensagens do compilador e do `go vet`, lidas da saída de texto do `go`:
/// `./double.go:6:2: declared and not used: x`. O vet vem como `.checker`: num exercício o
/// `go test` recusa o código por ele; no Rascunho o programa roda assim mesmo, com avisos.
extension Diagnostic {
    /// Lê a saída de erro do `go build`, do `go test -c` ou do `go vet`. `sources` dá o texto de
    /// cada arquivo, para desenhar a linha apontada. Linhas que não são mensagens (o `go`
    /// reclamando do módulo, por exemplo) viram um erro com o texto cru.
    static func parseGo(_ output: String, sources: [String: String] = [:], vetIsWarning: Bool = false) -> [Diagnostic] {
        struct Pending {
            var vet: Bool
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
            // `# exercise [exercise.test]` abre a compilação; `# [exercise]`, o vet.
            if line.hasPrefix("# ") {
                inVet = line.hasPrefix("# [")
                continue
            }
            if let match = line.firstMatch(of: /^(?:\.\/)?([^\s:]+\.go):(\d+)(?::(\d+))?: (.*)$/) {
                pending.append(Pending(vet: inVet || vetIsWarning || line.contains(": vet: "),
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
            // O vet às vezes prefixa "vet: " na mensagem, e escreve os tipos do aluno com o nome do
            // módulo do app: `exercise.Scoreboard contains sync.Mutex`.
            let message = item.message.trimmingPrefix("vet: ").replacingOccurrences(of: GoRunner.module + ".", with: "")
            out.append(Diagnostic(
                id: out.count,
                level: item.vet && vetIsWarning ? .warning : .error,
                source: item.vet ? .checker : .compiler,
                message: message,
                file: item.file,
                line: item.line,
                column: item.column,
                rendered: snippet(sources[item.file], line: item.line, column: item.column, counting: .bytes)
                    ?? "\(item.file):\(item.line)\(item.column.map { ":\($0)" } ?? ""): \(message)"
            ))
        }
        // O compilador não conhece `while`: lê uma variável solta, perde a conta das chaves e acusa também
        // uma linha certa lá embaixo.
        let strayed = Set(out.filter(\.readsWhile).compactMap(\.file))
        out.removeAll { $0.file.map(strayed.contains) == true && $0.message.contains("non-declaration statement outside function body") }
        // Num `do { x++ } while …`, o `do {` é lido como um literal composto, e a primeira queixa seria do `x++`,
        // que está certo.
        for stray in out.filter(\.readsWhile) {
            guard let file = stray.file, let last = stray.line, let source = sources[file] else { continue }
            let above = source.components(separatedBy: "\n").prefix(last - 1)
            guard let opening = above.lastIndex(where: { $0.contains(/^\s*do\s*\{/) }) else { continue }
            out.removeAll {
                $0.file == file && $0.source == .compiler && !$0.readsWhile && $0.line.map { $0 > opening && $0 <= last } == true
                    && ($0.message.contains("in composite literal") || $0.message.contains("expected expression"))
            }
        }
        let text = loose.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.isEmpty {
            out.append(Diagnostic(id: out.count, level: .error, source: .compiler,
                                  message: text.split(separator: "\n").first.map(String.init) ?? text, rendered: text))
        }
        return out
    }

    /// Um erro de sintaxe na linha de um `while`, que o Go não tem. A mensagem não o cita: só o trecho mostra.
    var readsWhile: Bool {
        guard message.hasPrefix("syntax error"), let shown = rendered.split(separator: "\n").first,
              let code = shown.split(separator: "│", maxSplits: 1).last else { return false }
        return GoLanguage().withoutCommentsAndStrings(String(code)).contains(/(?:^|[;{}])\s*while\b\s*[^\s:=.,]/)
    }
}
