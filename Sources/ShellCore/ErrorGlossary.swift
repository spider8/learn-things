import CodeCore
import LearnCore

/// The messages from bash and the macOS tools that beginners run into most, explained in English
/// and Portuguese. The explanation is chosen by the message text, which is always in English (the
/// app runs everything with `LANG=en_US.UTF-8`). The snippets and the order are here; each
/// explanation's title and text are in `Resources/shell/<idioma>/glossary.json`.
public enum ErrorGlossary {
    /// The first explanation whose snippet shows up in the message.
    public static func match(_ message: String, in language: AppLanguage) -> GlossaryEntry? {
        glossary(language).match(message)
    }

    /// The explanations for the lines of a standard error output, without repeats.
    public static func matches(in stderr: String, language: AppLanguage) -> [GlossaryEntry] {
        glossary(language).matches(inOutput: stderr)
    }

    public static func entry(id: String, in language: AppLanguage) -> GlossaryEntry? {
        glossary(language).entry(id: id)
    }

    public static func all(in language: AppLanguage) -> [GlossaryEntry] { glossary(language).all }

    static func glossary(_ language: AppLanguage) -> MessageGlossary { language == .pt ? portuguese : english }

    static let portuguese = MessageGlossary(.shell, .pt, patterns: patterns)
    static let english = MessageGlossary(.shell, .en, patterns: patterns)

    /// Each explanation's snippets, by id. In order: the more specific messages before the more
    /// general ones.
    static let patterns: KeyValuePairs<String, [String]> = [
        "crlf": ["$'\\r'", "^M"],
        "bash4": ["-A: invalid option", "mapfile: command not found", "readarray: command not found", "^^}: bad substitution",
                  ",,}: bad substitution", "^}: bad substitution"],
        "nao-encontrado": ["command not found"],
        "token-inesperado": ["syntax error near unexpected token"],
        "fim-inesperado": ["unexpected end of file", "unexpected EOF while looking for matching"],
        "array-vazio": ["[@]: unbound variable", "[*]: unbound variable"],
        "nao-definida": ["unbound variable"],
        "substituicao": ["bad substitution"],
        "inteiro-esperado": ["integer expression expected"],
        "muitos-argumentos": ["too many arguments"],
        "operador-unario": ["unary operator expected", "binary operator expected"],
        "colchete": ["missing `]'", "missing `]]'"],
        "base": ["value too great for base"],
        "divisao-zero": ["division by 0"],
        "so-inteiros": ["invalid arithmetic operator"],
        "operando": ["operand expected", "syntax error in expression"],
        "redirecionamento": ["ambiguous redirect"],
        "somente-leitura": ["readonly variable"],
        "identificador": ["not a valid identifier"],
        "indice": ["bad array subscript"],
        "opcao-invalida": ["invalid option", "illegal option", "unrecognized option"],
        "sed-s": ["unterminated substitute", "unescaped newline inside substitute pattern", "unterminated s command"],
        "awk-sintaxe": ["awk: syntax error", "awk: illegal statement", "awk: non-terminated"],
        "sem-arquivo": ["No such file or directory"],
        "permissao": ["Permission denied"],
        "e-pasta": ["Is a directory"],
    ]
}
