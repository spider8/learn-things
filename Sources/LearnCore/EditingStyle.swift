/// How the code editor treats the language.
public struct EditingStyle: Sendable {
    /// What Tab inserts and what one indent level is worth: four spaces (rustfmt), one tab (gofmt),
    /// two spaces (shell, TypeScript, SQL).
    public let indent: String
    /// What ⌘/ puts at the start of the line: `//`, `--` or `#`.
    public let lineComment: String
    /// Words at the end of a line that make the next one go in a level: `{`, `then`, `do`. The
    /// match of each `{`, `(` and `[` here goes back a level when typed at the start of a line.
    public let openers: [String]
    /// Words that, alone at the start of a line, go back a level: `fi`, `done`, `esac`.
    public let closers: Set<String>
    /// Between a `{` and the `}` already right after it, Enter opens an empty line in the middle.
    public let splitsPairs: Bool
    /// The indent only states the level, and can shrink in a narrow column. In SQL it also aligns a
    /// line with the one above.
    public let indentsByLevel: Bool

    public init(indent: String, lineComment: String, openers: [String], closers: Set<String> = [], splitsPairs: Bool, indentsByLevel: Bool = false) {
        self.indent = indent
        self.lineComment = lineComment
        self.openers = openers
        self.closers = closers
        self.splitsPairs = splitsPairs
        self.indentsByLevel = indentsByLevel
    }
}
