import Foundation
import LearnCore

/// A point in the code: file, line, and, when known, column.
public struct SourceLocation: Sendable, Hashable {
    public let file: String
    public let line: Int
    public let column: Int?

    public init(file: String, line: Int, column: Int? = nil) {
        self.file = file
        self.line = line
        self.column = column
    }
}

/// A message about the learner's code: a compiler or syntax error, a warning from a checker (`go
/// vet`, ShellCheck, Clippy), or a complaint from the program as it runs.
public struct Diagnostic: Sendable, Hashable, Identifiable {
    public enum Level: String, Sendable, Hashable {
        /// It doesn't compile, or bash doesn't accept the script.
        case error
        /// It compiles and runs, but something looks wrong.
        case warning
        case note, help
        /// What the compiler writes with no known level.
        case other
    }

    public enum Source: String, Sendable, Hashable {
        /// The compiler (`rustc`, `go build`).
        case compiler
        /// A checker that runs alongside: `go vet`, ShellCheck.
        case checker
        /// The syntax read before running (`bash -n`): the program doesn't even start.
        case syntax
        /// The program complained in the middle of the run and may have gone on.
        case runtime
        /// The compiler, on the test file: the learner's code compiles, but the tests can't use it
        /// (a name is missing, or a type is different).
        case tests
    }

    public let id: Int
    public let level: Level
    public let source: Source
    /// The message as the tool wrote it.
    public let message: String
    public let file: String?
    public let line: Int?
    public let column: Int?
    /// The error or warning code: `E0382`, `SC2086`.
    public let code: String?
    /// The name of a Rust lint (`unused_variables`), which is not an error code.
    public let lint: String?
    /// The long explanation the tool itself gives (`rustc --explain`), in English.
    public let explanation: String?
    /// The text as the terminal would show it, with the code snippet and the mark at the column.
    public let rendered: String

    public init(id: Int, level: Level, source: Source = .compiler, message: String, file: String? = nil, line: Int? = nil,
                column: Int? = nil, code: String? = nil, lint: String? = nil, explanation: String? = nil, rendered: String? = nil) {
        self.id = id
        self.level = level
        self.source = source
        self.message = message
        self.file = file
        self.line = line
        self.column = column
        self.code = code
        self.lint = lint
        self.explanation = explanation
        self.rendered = rendered ?? message
    }

    /// The same diagnostic pointing somewhere else, with another snippet drawn.
    public func moved(line: Int?, column: Int?, rendered: String?) -> Diagnostic {
        Diagnostic(id: id, level: level, source: source, message: message, file: file, line: line, column: column,
                   code: code, lint: lint, explanation: explanation, rendered: rendered ?? self.rendered)
    }

    /// An exercise's messages without the noise of the test file, which the learner didn't write.
    /// Warnings from there go away. Errors from there do too, while the learner's file doesn't
    /// compile: they are almost always a consequence. When only they are left, they become
    /// `.tests`.
    public static func ofExercise(_ diagnostics: [Diagnostic], testFiles: Set<String>) -> [Diagnostic] {
        func inTests(_ d: Diagnostic) -> Bool { d.file.map(testFiles.contains) ?? false }
        let own = diagnostics.filter { !inTests($0) }
        if own.contains(where: { $0.level == .error }) { return own }
        return own + diagnostics.filter { inTests($0) && $0.level == .error }.map { d in
            Diagnostic(id: d.id, level: d.level, source: .tests, message: d.message, file: d.file, line: d.line, column: d.column,
                       code: d.code, lint: d.lint, explanation: d.explanation, rendered: d.rendered)
        }
    }

    /// The same diagnostic without the lines that `code` doesn't have. An unclosed block is only
    /// noticed at the end of the file: on the test line the app appends to Rust, or on the empty
    /// line after the last one. The error then points at the end of the last written line, and the
    /// drawing stops there.
    public func within(_ code: String, file: String) -> Diagnostic {
        let lines = code.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
        guard let line = line(in: file), let last = lines.lastIndex(where: { !$0.allSatisfy(\.isWhitespace) }) else { return self }
        let end = (line: last + 1, column: lines[last].count + 1)
        let place = try! Regex("(\(NSRegularExpression.escapedPattern(for: file))):(\\d+)(?::\\d+)?\\b", as: (Substring, Substring, Substring).self)
        let drawing = Self.drawing(rendered, upTo: end.line, text: String(lines[last]).replacingOccurrences(of: "\t", with: "    "))
            .replacing(place) { (Int($0.output.2) ?? 0) > end.line ? "\(file):\(end.line):\(end.column)" : String($0.output.0) }
        return line > end.line ? moved(line: end.line, column: end.column, rendered: drawing)
            : moved(line: line, column: column, rendered: drawing)
    }

    /// The drawn snippet, without the numbered lines after `last`, whose text is `text`. A mark
    /// that sat on them moves to the end of the last one.
    private static func drawing(_ rendered: String, upTo last: Int, text: String) -> String {
        var drawn: [String] = []
        var drewLast = false
        var skipping = false
        for row in rendered.components(separatedBy: "\n") {
            if let m = row.firstMatch(of: /^( *)(\d+) ([|│])/), let number = Int(m.output.2) {
                skipping = number > last
                drewLast = drewLast || number == last
                if skipping, !drewLast {
                    let width = m.output.1.count + m.output.2.count
                    let shown = String(last)
                    drawn.append(String(repeating: " ", count: max(0, width - shown.count)) + "\(shown) \(m.output.3) \(text)")
                    drawn.append(String(repeating: " ", count: width) + " \(m.output.3) " + String(repeating: " ", count: text.count) + "^")
                    drewLast = true
                }
            } else if skipping, let m = row.firstMatch(of: /^( *\| \|)_+\^(.*)$/), drawn.last?.hasSuffix("^") != true {
                // The closing of a multi-line mark (a comment that doesn't end).
                drawn.append(m.output.1 + String(repeating: "_", count: text.count + 1) + "^" + m.output.2)
            } else if skipping, let m = row.firstMatch(of: /^( *) ([|│]) .*\^/), drawn.last?.hasPrefix("\(last) \(m.output.2) ") == true {
                drawn.append("\(m.output.1) \(m.output.2) " + String(repeating: " ", count: text.count) + "^")
            } else if skipping, row.firstMatch(of: /^ *[|│]/) == nil {
                skipping = false
            }
            if !skipping { drawn.append(row) }
        }
        return drawn.joined(separator: "\n")
    }

    /// A failure of the app, not of the learner's code: no file or line.
    public static func appError(_ message: String) -> Diagnostic {
        Diagnostic(id: 0, level: .error, message: message)
    }

    /// The line, if the message falls in the given file.
    public func line(in file: String) -> Int? {
        guard let own = self.file, Self.matches(own, file: file) else { return nil }
        return line
    }

    /// Cargo writes `src/main.rs` where rustc alone would write `main.rs`: both count.
    public static func matches(_ spanFile: String, file: String) -> Bool {
        spanFile == file || spanFile == "src/\(file)" || (file.hasPrefix("src/") && spanFile == String(file.dropFirst(4)))
    }

    /// `  6 │ 	x := 3` and, below it, a `^` at the column. Tabs become four spaces on both
    /// lines, so that the mark lands in the right place. `column` counts as the tool counts: in
    /// bytes (Go) or in terminal columns, with a tab worth up to 8 (ShellCheck).
    public static func snippet(_ source: String?, line: Int, column: Int?, counting: ColumnUnit = .characters) -> String? {
        guard let source else { return nil }
        let lines = source.components(separatedBy: "\n")
        guard line >= 1, line <= lines.count else { return nil }
        let text = lines[line - 1]
        let number = String(line)
        let gutter = String(repeating: " ", count: number.count)
        var out = "\(number) │ \(text.replacingOccurrences(of: "\t", with: "    "))"
        if let column, column >= 1 {
            let offset: Int
            switch counting {
            case .characters:
                offset = text.prefix(column - 1).reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
            case .bytes:
                let prefix = String(decoding: Array(text.utf8).prefix(column - 1), as: UTF8.self)
                offset = prefix.reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
            case .terminal:
                var shown = 0
                var counted = 1
                for c in text {
                    if counted >= column { break }
                    counted += c == "\t" ? 8 - ((counted - 1) % 8) : 1
                    shown += c == "\t" ? 4 : 1
                }
                offset = shown
            }
            out += "\n\(gutter) │ " + String(repeating: " ", count: offset) + "^"
        }
        return out
    }

    public enum ColumnUnit: Sendable {
        case characters
        /// Go counts the column in bytes.
        case bytes
        /// ShellCheck counts a tab as up to 8 columns.
        case terminal
    }
}
