import Foundation

/// The role of a span of code, for the editor and code blocks to paint. It is the union of the
/// roles the courses' highlighters recognize; each course uses the ones its language has.
public enum HighlightKind: Sendable, Hashable {
    case keyword, type, function, string, number, comment, punctuation, op
    /// Rust: `println!`, `'a`, `#[derive]`.
    case macro, lifetime, attribute
    /// Go and Shell: built-in functions and constants (`len`, `nil`, `echo`).
    case builtin, constant
    /// Shell: the command name, `$variavel` and `-opcao`.
    case command, variable, option
    /// TypeScript: regular expressions and object keys before `:`.
    case regex, key
    /// EBNF: the rule name, nonterminals and terminals.
    case ruleName, nonterminal, terminal
    /// SQL: column and table names and parameters (`$1`).
    case identifier, parameter
}

public struct HighlightSpan: Sendable, Hashable {
    /// In UTF-16 units, as `NSTextView` counts.
    public let range: NSRange
    public let kind: HighlightKind

    public init(range: NSRange, kind: HighlightKind) {
        self.range = range
        self.kind = kind
    }
}
