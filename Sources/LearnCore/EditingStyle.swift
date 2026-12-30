/// Como o editor de código trata a linguagem.
public struct EditingStyle: Sendable {
    /// O que o Tab insere e o que um nível de recuo vale: quatro espaços (rustfmt), uma
    /// tabulação (gofmt), dois espaços (shell, TypeScript, SQL).
    public let indent: String
    /// O que ⌘/ põe no começo da linha: `//`, `--` ou `#`.
    public let lineComment: String
    /// Palavras no fim de uma linha que fazem a seguinte entrar um nível: `{`, `then`, `do`. O
    /// par de cada `{`, `(` e `[` daqui volta um nível quando é digitado no começo da linha.
    public let openers: [String]
    /// Palavras que, sozinhas no começo da linha, voltam um nível: `fi`, `done`, `esac`.
    public let closers: Set<String>
    /// Entre um `{` e o `}` que já está logo depois, o Enter abre uma linha vazia no meio.
    public let splitsPairs: Bool
    /// O recuo só diz o nível, e pode encolher numa coluna estreita. No SQL ele também alinha uma linha com a de cima.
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
