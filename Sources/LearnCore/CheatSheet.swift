import Foundation

/// A chapter's closing cheat sheet, in a ```` ```cola ```` block:
///
/// ```text
/// cut -d, -f2     field 2, comma separated
/// NF  NR          no. of fields, line number
/// i\  a\  c\      inserts before, appends after, replaces the line
///                 (on macOS, the text goes on the next line)
/// ```
///
/// Two or more spaces separate the parts of a line: the last one is the explanation, and the ones
/// before are commands. A one-part line is a command with no explanation. An indented line
/// continues the explanation of the one above.
public struct CheatSheet: Sendable, Hashable {
    public let rows: [Row]

    public struct Row: Sendable, Hashable {
        /// One command, or the ones the line explains together.
        public let commands: [String]
        public let explanation: String?
    }

    public init(_ text: String, language: AppLanguage = .en) throws(DrawingParseError) {
        var rows: [Row] = []
        for (i, line) in text.components(separatedBy: "\n").enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { continue }
            if line.first?.isWhitespace == true {
                guard let last = rows.last, let explanation = last.explanation else {
                    throw DrawingParseError(line: i + 1, message: language.t("no explanation above to continue", "não há explicação acima para continuar"), language: language)
                }
                rows[rows.count - 1] = Row(commands: last.commands, explanation: explanation + " " + trimmed)
                continue
            }
            let parts = trimmed.split(separator: /\s{2,}/).map(String.init)
            rows.append(parts.count == 1 ? Row(commands: parts, explanation: nil)
                                         : Row(commands: parts.dropLast(), explanation: parts.last))
        }
        guard !rows.isEmpty else {
            throw DrawingParseError(line: 0, message: language.t("empty cheat sheet", "cola vazia"), language: language)
        }
        self.rows = rows
    }
}
