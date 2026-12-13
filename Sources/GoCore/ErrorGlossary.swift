import Foundation
import LearnCore

/// As mensagens do compilador, do `go vet` e do runtime que mais aparecem para quem começa,
/// explicadas em inglês e em português. O Go não numera os erros como o rustc: a explicação é
/// escolhida pelo texto da mensagem.
public enum ErrorGlossary {
    public struct Entry: Sendable, Hashable, Identifiable {
        /// Um nome curto e estável, usado nos testes.
        public let id: String
        public let title: String
        /// Markdown curto: o que aconteceu e o conserto mais comum.
        public let text: String
        /// Trechos que identificam a mensagem; basta um aparecer.
        let patterns: [String]
    }

    /// A primeira explicação cujo trecho aparece na mensagem. Os trechos são os mesmos nos dois
    /// idiomas: a mensagem do Go é sempre em inglês.
    public static func match(_ message: String, in language: AppLanguage) -> Entry? {
        entries.first { entry in entry.patterns.contains { message.contains($0) } }.map { $0.localized(language) }
    }

    public static func entry(id: String, in language: AppLanguage) -> Entry? {
        entries.first { $0.id == id }.map { $0.localized(language) }
    }

    public static func all(in language: AppLanguage) -> [Entry] { entries.map { $0.localized(language) } }

    /// Em ordem: as mensagens mais específicas antes das mais gerais.
    static let entries: [Entry] = [
        // Compilador
        Entry(id: "nao-usada", title: "Variável declarada e nunca usada",
              text: "No Go, uma variável local que ninguém lê é erro de compilação, não aviso. Use a variável, apague a declaração, ou troque o nome por `_` se um valor de retorno precisa ser recebido e descartado.",
              patterns: ["declared and not used"]),
        Entry(id: "import-nao-usado", title: "Pacote importado e nunca usado",
              text: "Todo `import` precisa ser usado no arquivo. Apague a linha, ou use o pacote. Os editores com `goimports` fazem isso sozinhos ao salvar.",
              patterns: ["imported and not used"]),
        Entry(id: "sem-retorno", title: "Falta o return",
              text: "A função declara um tipo de retorno, mas algum caminho chega ao fim do corpo sem `return`. O compilador não adivinha um valor: acrescente um `return` no fim, ou num `else` que cubra o caso que falta.",
              patterns: ["missing return"]),
        Entry(id: "sem-variavel-nova", title: ":= sem variável nova",
              text: "O `:=` declara pelo menos uma variável nova. Se todas as da esquerda já existem neste escopo, use `=` para atribuir.",
              patterns: ["no new variables on left side of :="]),
        Entry(id: "quantidade-valores", title: "Quantidade de valores não bate",
              text: "Dos dois lados do `=` ou do `:=` precisa haver o mesmo número de coisas. Uma função que devolve dois valores pede duas variáveis: `n, err := strconv.Atoi(s)`. Para descartar um, use `_`.",
              patterns: ["assignment mismatch"]),
        Entry(id: "argumentos", title: "Número errado de argumentos",
              text: "A chamada passa mais ou menos argumentos do que a função declara. O Go não tem argumento opcional nem valor padrão: as linhas `have` e `want` mostram o que foi passado e o que a assinatura pede.",
              patterns: ["not enough arguments in call", "too many arguments in call"]),
        Entry(id: "valores-de-retorno", title: "Número errado de valores no return",
              text: "O `return` devolve uma quantidade de valores diferente da que a assinatura declara. Uma função `(int, error)` sempre devolve os dois: `return 0, err` ou `return n, nil`.",
              patterns: ["too many return values", "not enough return values"]),
        Entry(id: "condicao-nao-booleana", title: "Condição que não é bool",
              text: "O `if` e o `for` só aceitam `bool`. Número, texto ou ponteiro não viram verdadeiro ou falso sozinhos: compare explicitamente, como `if n != 0` ou `if p != nil`.",
              patterns: ["non-boolean condition", "non-boolean"]),
        Entry(id: "transborda", title: "A constante não cabe no tipo",
              text: "O valor passa do maior (ou do menor) número que o tipo guarda: `byte` vai de 0 a 255, `int8` de -128 a 127. Escolha um tipo maior, ou confira a conta.",
              patterns: ["overflows"]),
        Entry(id: "restricao-operador", title: "Operador que a restrição não garante",
              text: "Dentro de uma função genérica, só valem as operações que **todos** os tipos da restrição aceitam. Com `any`, nem `>` nem `+` estão garantidos. Use uma restrição que os inclua: `cmp.Ordered` para comparar, ou uma interface como `~int | ~float64` para somar.",
              patterns: ["cannot use operator"]),
        Entry(id: "sem-inferencia", title: "O tipo genérico não pôde ser deduzido",
              text: "O Go deduz os parâmetros de tipo pelos argumentos. Quando nenhum argumento usa o parâmetro, não há de onde tirar: escreva o tipo na chamada, como em `Zero[int]()`.",
              patterns: ["cannot infer"]),
        Entry(id: "tipos-misturados", title: "Tipos diferentes na mesma conta",
              text: "O Go não converte números sozinho: `int` com `float64`, ou `int` com `int64`, não se somam nem se comparam. Converta um dos lados de propósito, como `float64(n)` ou `int64(x)`.",
              patterns: ["mismatched types"]),
        Entry(id: "falta-til", title: "Tipo definido fora da restrição",
              text: "Na restrição, `float64` aceita só o próprio `float64`. Um tipo criado a partir dele, como `type Reais float64`, fica de fora. Com `~float64`, a restrição aceita todos os tipos cuja base é `float64`.",
              patterns: ["possibly missing ~"]),
        Entry(id: "nao-implementa", title: "O tipo não satisfaz a interface",
              text: "Falta um método da interface, ou ele tem outra assinatura. Um caso comum: o método foi escrito com receptor de ponteiro (`func (c *Conta) …`), e aí só `*Conta` satisfaz a interface, não `Conta`. Passe `&valor`, ou mude o receptor.",
              patterns: ["does not implement", "does not satisfy"]),
        Entry(id: "tipos-incompativeis", title: "Tipos incompatíveis",
              text: "O valor tem um tipo e o lugar espera outro. O Go só converte quando você pede: `string(r)` para uma runa, `strconv.Itoa(n)` para escrever um número, `float64(n)` entre números. Um tipo definido (`type Celsius float64`) também precisa de conversão explícita.",
              patterns: ["cannot use"]),
        Entry(id: "sem-campo-ou-metodo", title: "Campo ou método que não existe",
              text: "O tipo não tem esse campo nem esse método: erro de digitação, maiúscula trocada (`nome` e `Nome` são nomes diferentes), ou método definido para o ponteiro e chamado num valor que não pode ter o endereço tirado.",
              patterns: ["has no field or method"]),
        Entry(id: "nao-exportado", title: "Nome que o pacote não exporta",
              text: "De fora de um pacote, só se usa o que começa com letra maiúscula: `strings.ToUpper` existe para você, `strings.toUpper` não. O mesmo vale para os campos de uma struct de outro pacote. Use o nome exportado, ou o método que o pacote oferece para aquele dado.",
              patterns: ["cannot refer to unexported", "(but have "]),
        Entry(id: "indefinido", title: "Nome não definido",
              text: "O nome não existe neste escopo: erro de digitação, variável declarada dentro de um bloco `{}` que já fechou, ou um nome de outro pacote escrito com minúscula. Só o que começa com letra maiúscula sai do pacote.",
              patterns: ["undefined:"]),
        Entry(id: "nao-atribuivel", title: "Isso não aceita atribuição",
              text: "Do lado esquerdo do `=` precisa estar algo que guarda valor: uma variável, um campo, um elemento de slice ou de mapa. Constantes não mudam, e uma `string` não se altera por índice: monte uma nova, ou converta para `[]byte` ou `[]rune`.",
              patterns: ["cannot assign to"]),
        Entry(id: "chave-invalida", title: "Tipo que não pode ser chave de mapa",
              text: "A chave de um mapa precisa ser comparável com `==`. Slices, mapas e funções não são. Para uma chave composta, use um array de tamanho fixo (`[2]int`) ou uma struct.",
              patterns: ["invalid map key type"]),
        Entry(id: "valor-ignorado", title: "Expressão calculada e jogada fora",
              text: "Uma conta ou comparação sozinha numa linha não faz nada, e o Go recusa. Guarde o resultado numa variável, ou use-o num `if` ou num `return`.",
              patterns: ["is not used"]),
        Entry(id: "indice-fixo", title: "Índice fora do array",
              text: "O índice é uma constante e o compilador já sabe que ele passa do tamanho do array. Os índices vão de `0` a `len(a)-1`.",
              patterns: ["out of bounds"]),
        Entry(id: "sintaxe", title: "Erro de sintaxe",
              text: "O compilador nem conseguiu ler o código. Os casos mais comuns: a `{` de um `func`, `if` ou `for` na linha de baixo (o Go insere um `;` no fim da linha e a separa do comando), falta de vírgula no fim de uma linha de uma lista que continua, e parênteses ou chaves que não fecham.",
              patterns: ["syntax error"]),
        // go vet
        Entry(id: "vet-formato", title: "Verbo de formatação não combina com o valor",
              text: "O `go vet` confere cada `%` do `Printf` contra o argumento correspondente: `%d` é para inteiros, `%s` para texto, `%v` para qualquer coisa. Também reclama de argumentos a mais ou a menos que os verbos.",
              patterns: ["format %", "wrong number of args", "call has arguments but no formatting directives", "missing argument for"]),
        Entry(id: "vet-println", title: "Verbo de formatação num Println",
              text: "O `Println` não entende `%d` nem `%s`: imprime o texto como está. Para formatar, use `fmt.Printf` (e termine com `\\n`) ou `fmt.Sprintf`.",
              patterns: ["possible Printf formatting directive"]),
        Entry(id: "vet-trava-copiada", title: "Mutex copiado",
              text: "Um `sync.Mutex` não pode ser copiado depois de usado: cada cópia tem a sua trava, e a proteção some. Passe a struct por ponteiro (`*Contador`) e use receptor de ponteiro nos métodos.",
              patterns: ["copies lock value", "passes lock by value", "lock by value"]),
        Entry(id: "vet-inalcancavel", title: "Código que nunca roda",
              text: "Há linhas depois de um `return` ou de um `panic` no mesmo bloco. Elas nunca executam: apague, ou reveja a lógica.",
              patterns: ["unreachable code"]),
        // Runtime
        Entry(id: "panico-nil", title: "Ponteiro nil",
              text: "O código seguiu um ponteiro (ou chamou um método por uma interface) que vale `nil`. Confira com `if p == nil` antes de usar, ou garanta que o valor seja criado antes, com `&Tipo{}` ou `new(Tipo)`.",
              patterns: ["nil pointer dereference", "invalid memory address"]),
        Entry(id: "panico-mapa-nil", title: "Escrita num mapa nil",
              text: "Um mapa declarado com `var m map[K]V` vale `nil`: dá para ler (volta o valor zero), mas escrever entra em pânico. Crie o mapa com `make(map[K]V)` ou com `map[K]V{}`.",
              patterns: ["assignment to entry in nil map"]),
        Entry(id: "panico-indice", title: "Índice fora do slice",
              text: "O índice passou do fim (ou veio negativo). Os índices válidos vão de `0` a `len(s)-1`, e um intervalo `s[a:b]` precisa de `b <= cap(s)`. Confira o tamanho antes, ou percorra com `range`.",
              patterns: ["index out of range", "slice bounds out of range"]),
        Entry(id: "panico-divisao", title: "Divisão inteira por zero",
              text: "Dividir um inteiro por zero entra em pânico (com `float64`, o resultado seria `+Inf`). Teste o divisor antes e devolva um erro.",
              patterns: ["integer divide by zero"]),
        Entry(id: "panico-deadlock", title: "Todas as goroutines travadas",
              text: "Todas as goroutines estão esperando e nenhuma pode continuar: um envio num canal sem buffer que ninguém recebe, um `range` num canal que nunca é fechado, ou um `wg.Wait()` com `Done` faltando. O runtime percebe e encerra o programa.",
              patterns: ["all goroutines are asleep"]),
        Entry(id: "panico-canal-fechado", title: "Canal fechado",
              text: "Enviar num canal já fechado, ou fechar um canal duas vezes, entra em pânico. Quem envia é quem fecha, e fecha uma vez só, quando não há mais nada a mandar.",
              patterns: ["send on closed channel", "close of closed channel", "close of nil channel"]),
        Entry(id: "panico-mapa-concorrente", title: "Mapa usado por várias goroutines",
              text: "Um mapa não aguenta escritas de duas goroutines ao mesmo tempo, e o runtime derruba o programa quando percebe. Proteja o mapa com um `sync.Mutex`, ou deixe uma goroutine só cuidar dele.",
              patterns: ["concurrent map"]),
        Entry(id: "panico-conversao", title: "Asserção de tipo errada",
              text: "`v.(T)` entra em pânico quando a interface guarda outro tipo. Use a forma com dois valores, `t, ok := v.(T)`, ou um `switch v.(type)`.",
              patterns: ["interface conversion"]),
    ]

    /// O título e o texto em inglês de cada entrada, pelo `id`. Os trechos e a ordem ficam só em
    /// `entries`.
    static let english: [String: (title: String, text: String)] = [
        "nao-usada": ("Variable declared and never used",
                      "In Go, a local variable that nobody reads is a compile error, not a warning. Use the variable, delete the declaration, or rename it to `_` if a return value has to be received and thrown away."),
        "import-nao-usado": ("Package imported and never used",
                             "Every `import` has to be used in the file. Delete the line, or use the package. Editors with `goimports` do this on their own when you save."),
        "sem-retorno": ("Missing return",
                        "The function declares a result type, but some path reaches the end of the body without a `return`. The compiler won't guess a value: add a `return` at the end, or in an `else` that covers the missing case."),
        "sem-variavel-nova": (":= with no new variable",
                              "`:=` declares at least one new variable. If every name on the left already exists in this scope, use `=` to assign."),
        "quantidade-valores": ("The number of values doesn't match",
                               "Both sides of `=` or `:=` need the same number of things. A function that returns two values needs two variables: `n, err := strconv.Atoi(s)`. Use `_` to throw one away."),
        "argumentos": ("Wrong number of arguments",
                       "The call passes more or fewer arguments than the function declares. Go has no optional arguments or default values: the `have` and `want` lines show what was passed and what the signature asks for."),
        "valores-de-retorno": ("Wrong number of values in return",
                               "The `return` gives back a different number of values than the signature declares. A function returning `(int, error)` always returns both: `return 0, err` or `return n, nil`."),
        "condicao-nao-booleana": ("A condition that isn't a bool",
                                  "`if` and `for` only take a `bool`. A number, a string or a pointer doesn't turn into true or false on its own: compare explicitly, as in `if n != 0` or `if p != nil`."),
        "transborda": ("The constant doesn't fit in the type",
                       "The value is past the largest (or smallest) number the type holds: `byte` goes from 0 to 255, `int8` from -128 to 127. Pick a bigger type, or check the arithmetic."),
        "restricao-operador": ("An operator the constraint doesn't guarantee",
                               "Inside a generic function, only the operations that **every** type in the constraint supports are allowed. With `any`, neither `>` nor `+` is guaranteed. Use a constraint that includes them: `cmp.Ordered` to compare, or an interface such as `~int | ~float64` to add."),
        "sem-inferencia": ("The generic type couldn't be inferred",
                           "Go infers type parameters from the arguments. When no argument uses the parameter, there's nothing to infer from: write the type in the call, as in `Zero[int]()`."),
        "tipos-misturados": ("Different types in the same expression",
                             "Go doesn't convert numbers on its own: `int` with `float64`, or `int` with `int64`, can't be added or compared. Convert one side on purpose, as in `float64(n)` or `int64(x)`."),
        "falta-til": ("A defined type left out of the constraint",
                      "In a constraint, `float64` accepts only `float64` itself. A type defined from it, such as `type Money float64`, is left out. With `~float64`, the constraint accepts every type whose underlying type is `float64`."),
        "nao-implementa": ("The type doesn't satisfy the interface",
                           "A method of the interface is missing, or it has a different signature. A common case: the method was written with a pointer receiver (`func (a *Account) …`), so only `*Account` satisfies the interface, not `Account`. Pass `&value`, or change the receiver."),
        "tipos-incompativeis": ("Mismatched types",
                                "The value has one type and the place expects another. Go only converts when you ask: `string(r)` for a rune, `strconv.Itoa(n)` to write a number, `float64(n)` between numbers. A defined type (`type Celsius float64`) also needs an explicit conversion."),
        "sem-campo-ou-metodo": ("No such field or method",
                                "The type has no field or method with that name: a typo, a different case (`name` and `Name` are different names), or a method defined on the pointer and called on a value whose address can't be taken."),
        "nao-exportado": ("A name the package doesn't export",
                          "From outside a package, you can only use what starts with an uppercase letter: `strings.ToUpper` is there for you, `strings.toUpper` isn't. The same goes for the fields of a struct from another package. Use the exported name, or the method the package offers for that data."),
        "indefinido": ("Undefined name",
                       "The name doesn't exist in this scope: a typo, a variable declared inside a `{}` block that has already closed, or a name from another package written in lowercase. Only what starts with an uppercase letter leaves the package."),
        "nao-atribuivel": ("This can't be assigned to",
                           "The left side of `=` has to be something that holds a value: a variable, a field, an element of a slice or a map. Constants don't change, and a `string` can't be changed by index: build a new one, or convert it to `[]byte` or `[]rune`."),
        "chave-invalida": ("A type that can't be a map key",
                           "A map key has to be comparable with `==`. Slices, maps and functions aren't. For a compound key, use a fixed-size array (`[2]int`) or a struct."),
        "valor-ignorado": ("An expression computed and thrown away",
                           "Arithmetic or a comparison alone on a line does nothing, and Go refuses it. Store the result in a variable, or use it in an `if` or a `return`."),
        "indice-fixo": ("Index out of the array",
                        "The index is a constant, and the compiler already knows it's past the array's length. Indexes go from `0` to `len(a)-1`."),
        "sintaxe": ("Syntax error",
                    "The compiler couldn't even read the code. The most common causes: the `{` of a `func`, `if` or `for` on the next line (Go inserts a `;` at the end of the line and splits it from the statement), a missing comma at the end of a line in a list that goes on, and parentheses or braces that don't close."),
        "vet-formato": ("Formatting verb doesn't match the value",
                        "`go vet` checks each `%` in a `Printf` against its argument: `%d` is for integers, `%s` for strings, `%v` for anything. It also complains about more or fewer arguments than verbs."),
        "vet-println": ("A formatting verb in a Println",
                        "`Println` doesn't understand `%d` or `%s`: it prints the text as it is. To format, use `fmt.Printf` (and end with `\\n`) or `fmt.Sprintf`."),
        "vet-trava-copiada": ("Mutex copied",
                              "A `sync.Mutex` must not be copied after use: each copy has its own lock, and the protection is gone. Pass the struct by pointer (`*Counter`) and use pointer receivers on its methods."),
        "vet-inalcancavel": ("Code that never runs",
                             "There are lines after a `return` or a `panic` in the same block. They never run: delete them, or rethink the logic."),
        "panico-nil": ("Nil pointer",
                       "The code followed a pointer (or called a method through an interface) that is `nil`. Check with `if p == nil` before using it, or make sure the value is created first, with `&Type{}` or `new(Type)`."),
        "panico-mapa-nil": ("Write to a nil map",
                            "A map declared with `var m map[K]V` is `nil`: you can read from it (you get the zero value), but writing panics. Create the map with `make(map[K]V)` or `map[K]V{}`."),
        "panico-indice": ("Index out of the slice",
                          "The index went past the end (or was negative). Valid indexes go from `0` to `len(s)-1`, and a range `s[a:b]` needs `b <= cap(s)`. Check the length first, or loop with `range`."),
        "panico-divisao": ("Integer division by zero",
                           "Dividing an integer by zero panics (with `float64`, the result would be `+Inf`). Check the divisor first and return an error."),
        "panico-deadlock": ("All goroutines are stuck",
                            "Every goroutine is waiting and none can go on: a send on an unbuffered channel that nobody receives, a `range` over a channel that is never closed, or a `wg.Wait()` with a missing `Done`. The runtime notices and ends the program."),
        "panico-canal-fechado": ("Closed channel",
                                 "Sending on a closed channel, or closing a channel twice, panics. The sender is the one who closes, and closes once, when there's nothing left to send."),
        "panico-mapa-concorrente": ("A map used by several goroutines",
                                    "A map can't take writes from two goroutines at the same time, and the runtime brings the program down when it notices. Protect the map with a `sync.Mutex`, or let a single goroutine own it."),
        "panico-conversao": ("Wrong type assertion",
                             "`v.(T)` panics when the interface holds another type. Use the two-value form, `t, ok := v.(T)`, or a `switch v.(type)`."),
    ]
}

extension ErrorGlossary.Entry {
    func localized(_ language: AppLanguage) -> Self {
        guard language == .en, let english = ErrorGlossary.english[id] else { return self }
        return Self(id: id, title: english.title, text: english.text, patterns: patterns)
    }
}
