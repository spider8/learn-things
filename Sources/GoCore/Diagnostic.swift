import CodeCore
import Foundation
import LearnCore

/// The compiler and `go vet` messages, read from `go`'s text output: `./double.go:6:2: declared and
/// not used: x`. Vet comes as `.checker`: in an exercise `go test` rejects the code because of it;
/// in the Playground the program runs anyway, with warnings.
extension Diagnostic {
    /// Reads the error output of `go build`, `go test -c` or `go vet`. `sources` gives each file's
    /// text, to draw the line pointed at. Lines that aren't messages (`go` complaining about the
    /// module, for example) become an error with the raw text.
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
            // `# exercise [exercise.test]` opens the compilation; `# [exercise]`, vet.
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
            // `have (int)` and `want (string)` continue the message above.
            if line.hasPrefix("\t"), !pending.isEmpty {
                pending[pending.count - 1].message += "\n" + line.trimmingCharacters(in: .whitespaces)
                continue
            }
            // Noise that repeats what the messages already say.
            if line.hasPrefix("FAIL") || line.hasPrefix("exit status") || line.hasSuffix(": too many errors") { continue }
            loose.append(line)
        }

        var out: [Diagnostic] = []
        for item in pending {
            // Vet sometimes prefixes "vet: " to the message, and writes the learner's types with
            // the name of the app's module: `exercise.Scoreboard contains sync.Mutex`.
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
        // The compiler doesn't know `while`: it reads a stray variable, loses count of the braces
        // and also blames a correct line further down.
        let strayed = Set(out.filter(\.readsWhile).compactMap(\.file))
        out.removeAll { $0.file.map(strayed.contains) == true && $0.message.contains("non-declaration statement outside function body") }
        // In a `do { x++ } while …`, the `do {` is read as a composite literal, and the first
        // complaint would be about `x++`, which is correct.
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

    /// A syntax error on the line of a `while`, which Go doesn't have. The message doesn't mention
    /// it: only the snippet shows it.
    var readsWhile: Bool {
        guard message.hasPrefix("syntax error"), let shown = rendered.split(separator: "\n").first,
              let code = shown.split(separator: "│", maxSplits: 1).last else { return false }
        return GoLanguage().withoutCommentsAndStrings(String(code)).contains(/(?:^|[;{}])\s*while\b\s*[^\s:=.,]/)
    }
}
