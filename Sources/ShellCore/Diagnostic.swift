import CodeCore
import Foundation
import LearnCore

/// The messages about a script: a syntax error from `bash -n`, a bash complaint at run time
/// (`conta.sh: line 4: x: command not found`) or a ShellCheck warning (`.checker`).
extension Diagnostic {
    /// The bash complaints that cite a line of the script: `conta.sh: line 4: …`. Bash repeats the
    /// line of a syntax error in a second message (`` conta.sh: line 4: `fi' ``), which is dropped
    /// here: the drawn snippet already shows the line.
    public static func parseBash(_ stderr: String, file: String, source: String?, origin: Source) -> [Diagnostic] {
        var out: [Diagnostic] = []
        var seen: Set<String> = []
        let stderr = showingCarriageReturns(stderr)
        let source = source.map(showingCarriageReturns)
        // The Windows line ending breaks the syntax far from where it is: the snippet is the first
        // line with it, not the one bash cites.
        let windowsLine = origin == .syntax ? source?.components(separatedBy: "\n").firstIndex { $0.hasSuffix("^M") }.map { $0 + 1 } : nil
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
                                  rendered: snippet(source, line: windowsLine ?? line, column: nil) ?? message))
            if out.count == runtimeLimit { break }
        }
        return out
    }

    /// A `\r` shows as `^M`, as in `cat -v`: written as it came, it can't be seen. Going character
    /// by character doesn't work, because in Swift `\r\n` is a single one.
    static func showingCarriageReturns(_ text: String) -> String {
        var out = String.UnicodeScalarView()
        for scalar in text.unicodeScalars {
            if scalar == "\r" { out.append(contentsOf: "^M".unicodeScalars) } else { out.append(scalar) }
        }
        return String(out)
    }

    /// A command that fails inside a loop complains on every iteration: the same complaint counts
    /// once, and those that change on every iteration stop here.
    private static let runtimeLimit = 50

    /// The output of `shellcheck -f gcc`: `script.sh:3:6: note: Double quote to prevent globbing… [SC2086]`.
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
