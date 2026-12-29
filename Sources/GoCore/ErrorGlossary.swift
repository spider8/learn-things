import CodeCore
import LearnCore

/// As mensagens do compilador, do `go vet` e do runtime que mais aparecem para quem começa,
/// explicadas em inglês e em português. O Go não numera os erros como o rustc: a explicação é
/// escolhida pelo texto da mensagem. Os trechos e a ordem ficam aqui; o título e o texto de cada
/// explicação, em `Resources/go/<idioma>/glossary.json`.
public enum ErrorGlossary {
    /// A primeira explicação cujo trecho aparece na mensagem.
    public static func match(_ message: String, in language: AppLanguage) -> GlossaryEntry? {
        if swapsStructs(message) { return entry(id: "struct-por-outra", in: language) }
        if definesInCondition(message) { return entry(id: "declaracao-na-condicao", in: language) }
        return glossary(language).match(message)
    }

    /// `cannot use x := 2 as value`: o nome e o valor ficam no meio do trecho.
    private static func definesInCondition(_ message: String) -> Bool {
        message.contains(/cannot use .+ := .+ as value/)
    }

    /// Uma struct onde o lugar pede outro tipo. Um trecho só não basta: `of struct type` também
    /// aparece quando se indexa ou se percorre uma struct.
    private static func swapsStructs(_ message: String) -> Bool {
        !message.contains("does not implement")
            && message.firstMatch(of: /^cannot (?:use|convert) .+ of struct type [^)]*\) (?:as|to type)\b/) != nil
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
        "import-nao-usado": ["imported and not used", "\" imported as "],
        "import-inexistente": ["no required module provides package", "is not in std"],
        "sem-retorno": ["missing return"],
        "sem-variavel-nova": ["no new variables on left side of :="],
        "quantidade-valores": ["assignment mismatch"],
        "argumentos": ["not enough arguments in call", "too many arguments in call"],
        "valores-de-retorno": ["too many return values", "not enough return values"],
        "condicao-nao-booleana": ["non-boolean condition", "non-boolean"],
        "transborda": ["overflows"],
        "restricao-operador": ["cannot use operator"],
        "sem-inferencia": ["cannot infer"],
        "comparar-com-nil": ["and untyped nil)"],
        "tipos-misturados": ["mismatched types"],
        "falta-til": ["possibly missing ~"],
        "fora-da-restricao": ["missing in ", "does not satisfy comparable"],
        "erro-no-lugar-do-valor": ["type error) as "],
        "valor-no-lugar-do-erro": ["(missing method Error)"],
        "nao-implementa": ["does not implement", "does not satisfy"],
        "struct-por-outra": [], // escolhida por `swapsStructs`
        "declaracao-na-condicao": [], // escolhida por `definesInCondition`
        "sem-while": [], // escolhida por `Diagnostic.readsWhile`
        "atribuicao-como-valor": ["cannot use assignment", "unexpected = in argument list", "unexpected = at end of statement"],
        "casas-na-constante": ["(truncated)"],
        "generico-sem-tipo": ["without instantiation"],
        "restricao-como-tipo": ["outside a type constraint"],
        "sublinhado-como-valor": ["cannot use _ as value"],
        "nil-sem-tipo": ["use of untyped nil"],
        "tipos-incompativeis": ["cannot use"],
        "conversao-invalida": ["cannot convert"],
        "campo-promovido": ["promoted field"],
        "versao-do-modulo": ["requires go1."],
        "metodo-de-ponteiro": ["cannot call pointer method"],
        "literal-de-struct": ["in struct literal"],
        "sem-campo-ou-metodo": ["has no field or method"],
        "nao-exportado": ["cannot refer to unexported", "(but have "],
        "resultado-escondido": ["not in scope at return"],
        "redeclarado": ["redeclared", "already declared at", "field and method with the same name"],
        "sem-main": ["function main is undeclared"],
        "main-com-parametros": ["func main must have no arguments"],
        "pacote-nao-main": ["is not a main package"],
        "indefinido": ["undefined:"],
        "nome-invalido-na-declaracao": ["on left side of :="],
        "fora-de-laco": ["is not in a loop"],
        "rotulo-sem-uso": ["defined and not used"],
        "rotulo-invalido": ["label not defined", "invalid break label", "invalid continue label"],
        "fallthrough-fora-do-lugar": ["fallthrough"],
        "caso-repetido": ["duplicate case", "multiple defaults"],
        "chave-repetida": ["duplicate key"],
        "metodo-em-tipo-alheio": ["cannot define new methods on non-local type"],
        "nao-e-ponteiro": ["cannot indirect"],
        "sem-endereco": ["cannot take address of"],
        "divisao-constante": ["invalid operation: division by zero"],
        "direcao-do-canal": ["receive-only channel", "send-only channel"],
        "nao-comparavel": ["cannot be compared", "can only be compared to nil", "comparing uncomparable type", "incomparable types in type set"],
        "operador-sem-sentido": ["not defined on", "non-numeric type"],
        "nao-e-funcao": ["is not a function"],
        "sem-resultado": ["(no value) used as value"],
        "varios-resultados": ["multiple-value"],
        "nao-e-constante": ["is not constant", "invalid array length"],
        "tipo-e-valor-trocados": ["is not an expression", "is not a type"],
        "nao-e-interface": ["is not an interface"],
        "falta-a-chamada": ["must be function call"],
        "ciclo-na-declaracao": ["initialization cycle", "invalid recursive type"],
        "range-invalido": ["cannot range over", "permits only one iteration variable", "permits no iteration variables"],
        "nao-indexavel": ["cannot index"],
        "nao-atribuivel": ["cannot assign to"],
        "chave-invalida": ["invalid map key type"],
        "valor-ignorado": ["is not used"],
        "indice-negativo": ["must not be negative"],
        "tamanho-maior-que-capacidade": ["length and capacity swapped"],
        "indice-fixo": ["out of bounds"],
        "sem-package": ["expected 'package'"],
        "texto-aberto": ["newline in string", "string not terminated"],
        "caractere-estranho": ["invalid character U+"],
        "escape-desconhecido": ["unknown escape"],
        "runa-vazia": ["empty rune literal", "newline in rune literal", "rune literal not terminated"],
        "runa-longa": ["more than one character in rune literal"],
        "incremento": ["unexpected ++", "unexpected --"],
        "parametro-com-padrao": ["unexpected = in parameter list"],
        "fora-de-funcao": ["non-declaration statement outside function body"],
        "else-embaixo": ["unexpected keyword else", "else must be"],
        "sintaxe": ["syntax error"],
        // go vet
        "vet-recursao": ["causes recursive"],
        "vet-texto-de-numero": ["yields a string of one rune"],
        "vet-resultado-ignorado": ["call not used"],
        "vet-cancelar": ["the cancel function"],
        "vet-formato": ["format %", "wrong number of args", "call has arguments but no formatting directives", "missing argument for"],
        "vet-println": ["possible Printf formatting directive"],
        "vet-trava-copiada": ["copies lock value", "passes lock by value", "lock by value"],
        "vet-inalcancavel": ["unreachable code"],
        // Runtime
        "pilha-estourada": ["stack overflow", "goroutine stack exceeds"],
        "panico-nil": ["nil pointer dereference", "invalid memory address"],
        "panico-mapa-nil": ["assignment to entry in nil map"],
        "panico-fatia": ["slice bounds out of range", "invalid slice indices"],
        "panico-indice": ["index out of range"],
        "panico-tamanho": ["makeslice: len out of range", "makeslice: cap out of range", "makechan: size out of range"],
        "panico-divisao": ["integer divide by zero"],
        "panico-unlock-sobrando": ["unlock of unlocked", "Unlock of unlocked"],
        "panico-waitgroup": ["negative WaitGroup counter"],
        "panico-deadlock-mutex": ["Lock on line", "Lock da linha"],
        "panico-deadlock": ["all goroutines are asleep"],
        "panico-canal-fechado": ["send on closed channel", "close of closed channel", "close of nil channel"],
        "panico-mapa-concorrente": ["concurrent map"],
        "corrida": ["WARNING: DATA RACE"],
        "panico-chave-sem-hash": ["hash of unhashable type"],
        "panico-iterador": ["continued iteration after"],
        "panico-conversao": ["interface conversion"],
    ]
}
