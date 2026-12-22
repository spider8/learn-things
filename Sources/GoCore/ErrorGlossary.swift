import CodeCore
import LearnCore

/// As mensagens do compilador, do `go vet` e do runtime que mais aparecem para quem começa,
/// explicadas em inglês e em português. O Go não numera os erros como o rustc: a explicação é
/// escolhida pelo texto da mensagem. Os trechos e a ordem ficam aqui; o título e o texto de cada
/// explicação, em `Resources/go/<idioma>/glossary.json`.
public enum ErrorGlossary {
    /// A primeira explicação cujo trecho aparece na mensagem.
    public static func match(_ message: String, in language: AppLanguage) -> GlossaryEntry? {
        glossary(language).match(message)
    }

    public static func entry(id: String, in language: AppLanguage) -> GlossaryEntry? {
        glossary(language).entry(id: id)
    }

    public static func all(in language: AppLanguage) -> [GlossaryEntry] { glossary(language).all }

    static func glossary(_ language: AppLanguage) -> MessageGlossary { language == .pt ? portuguese : english }

    static let portuguese = MessageGlossary(.go, .pt, patterns: patterns)
    static let english = MessageGlossary(.go, .en, patterns: patterns)

    /// Os trechos de cada explicação, pelo id. Em ordem: as mensagens mais específicas antes das
    /// mais gerais.
    static let patterns: KeyValuePairs<String, [String]> = [
        // Compilador
        "nao-usada": ["declared and not used"],
        "import-nao-usado": ["imported and not used"],
        "sem-retorno": ["missing return"],
        "sem-variavel-nova": ["no new variables on left side of :="],
        "quantidade-valores": ["assignment mismatch"],
        "argumentos": ["not enough arguments in call", "too many arguments in call"],
        "valores-de-retorno": ["too many return values", "not enough return values"],
        "condicao-nao-booleana": ["non-boolean condition", "non-boolean"],
        "transborda": ["overflows"],
        "restricao-operador": ["cannot use operator"],
        "sem-inferencia": ["cannot infer"],
        "tipos-misturados": ["mismatched types"],
        "falta-til": ["possibly missing ~"],
        "fora-da-restricao": ["missing in ", "does not satisfy comparable"],
        "nao-implementa": ["does not implement", "does not satisfy"],
        "tipos-incompativeis": ["cannot use"],
        "sem-campo-ou-metodo": ["has no field or method"],
        "nao-exportado": ["cannot refer to unexported", "(but have "],
        "indefinido": ["undefined:"],
        "nao-atribuivel": ["cannot assign to"],
        "chave-invalida": ["invalid map key type"],
        "valor-ignorado": ["is not used"],
        "indice-fixo": ["out of bounds"],
        "sem-package": ["expected 'package'"],
        "texto-aberto": ["newline in string", "string not terminated"],
        "runa-longa": ["more than one character in rune literal"],
        "sintaxe": ["syntax error"],
        // go vet
        "vet-recursao": ["causes recursive"],
        "vet-formato": ["format %", "wrong number of args", "call has arguments but no formatting directives", "missing argument for"],
        "vet-println": ["possible Printf formatting directive"],
        "vet-trava-copiada": ["copies lock value", "passes lock by value", "lock by value"],
        "vet-inalcancavel": ["unreachable code"],
        // Runtime
        "panico-nil": ["nil pointer dereference", "invalid memory address"],
        "panico-mapa-nil": ["assignment to entry in nil map"],
        "panico-indice": ["index out of range", "slice bounds out of range"],
        "panico-divisao": ["integer divide by zero"],
        "panico-deadlock": ["all goroutines are asleep"],
        "panico-canal-fechado": ["send on closed channel", "close of closed channel", "close of nil channel"],
        "panico-mapa-concorrente": ["concurrent map"],
        "panico-conversao": ["interface conversion"],
    ]
}
