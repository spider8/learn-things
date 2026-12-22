import CodeCore
import Foundation
import LearnCore

/// As mensagens sobre um script: um erro de sintaxe do `bash -n`, uma reclamação do bash durante
/// a execução (`conta.sh: line 4: x: command not found`) ou um aviso do ShellCheck (`.checker`).
extension Diagnostic {
    /// As reclamações do bash que citam uma linha do script: `conta.sh: line 4: …`. O bash repete
    /// a linha de um erro de sintaxe numa segunda mensagem (`` conta.sh: line 4: `fi' ``), que sai
    /// daqui: o trecho desenhado já mostra a linha.
    public static func parseBash(_ stderr: String, file: String, source: String?, origin: Source) -> [Diagnostic] {
        var out: [Diagnostic] = []
        var seen: Set<String> = []
        let escaped = NSRegularExpression.escapedPattern(for: file)
        let pattern = try! NSRegularExpression(pattern: "^(?:\\S*/)?\(escaped): line (\\d+): (.*)$")
        for raw in stderr.components(separatedBy: "\n") {
            let ns = raw as NSString
            guard let m = pattern.firstMatch(in: raw, range: NSRange(location: 0, length: ns.length)) else { continue }
            let line = Int(ns.substring(with: m.range(at: 1))) ?? 0
            let message = ns.substring(with: m.range(at: 2))
            if message.hasPrefix("`"), message.hasSuffix("'"), out.last?.line == line { continue }
            guard seen.insert("\(line):\(message)").inserted else { continue }
            out.append(Diagnostic(id: out.count, level: .error, source: origin, message: message, file: file, line: line,
                                  rendered: snippet(source, line: line, column: nil) ?? message))
            if out.count == runtimeLimit { break }
        }
        return out
    }

    /// Um comando que falha dentro de um laço reclama a cada volta: a mesma reclamação conta uma
    /// vez, e as que mudam a cada volta param aqui.
    private static let runtimeLimit = 50

    /// A saída do `shellcheck -f gcc`: `script.sh:3:6: note: Double quote to prevent globbing… [SC2086]`.
    public static func parseShellCheck(_ output: String, file: String, source: String?) -> [Diagnostic] {
        var out: [Diagnostic] = []
        for raw in output.components(separatedBy: "\n") {
            guard let m = raw.firstMatch(of: /^(?:.*\/)?([^\/:]+):(\d+):(\d+): (\w+): (.*?)(?: \[(SC\d+)\])?$/),
                  String(m.output.1) == file else { continue }
            let line = Int(m.output.2) ?? 0
            let column = Int(m.output.3)
            out.append(Diagnostic(id: out.count, level: .warning, source: .checker, message: String(m.output.5),
                                  file: file, line: line, column: column, code: m.output.6.map(String.init),
                                  rendered: snippet(source, line: line, column: column, counting: .terminal) ?? String(m.output.5)))
        }
        return out
    }
}
