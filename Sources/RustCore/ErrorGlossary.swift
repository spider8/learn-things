import Foundation
import LearnCore

/// Os erros do compilador que mais aparecem para quem começa, explicados em poucas linhas, em
/// inglês e em português. A explicação completa, em inglês, vem do próprio rustc
/// (`Diagnostic.explanation`).
public enum ErrorGlossary {
    public struct Entry: Sendable, Hashable {
        public let code: String
        public let title: String
        /// Markdown curto: o que aconteceu e o conserto mais comum.
        public let text: String
    }

    public static func entry(_ code: String?, in language: AppLanguage) -> Entry? {
        code.flatMap { table(language)[$0] }
    }

    public static func all(in language: AppLanguage) -> [Entry] {
        table(language).values.sorted { $0.code < $1.code }
    }

    static func table(_ language: AppLanguage) -> [String: Entry] {
        language == .pt ? portuguese : english
    }

    static let portuguese: [String: Entry] = Dictionary(uniqueKeysWithValues: [
        Entry(code: "E0004", title: "match sem cobrir todos os casos",
              text: "Um `match` precisa tratar todo valor possível. A mensagem lista o que ficou de fora: acrescente um braço para cada variante que falta, ou um `_ => …` se os casos restantes não importam. Prefira listar as variantes de um enum: quando surgir uma nova, o compilador avisa onde falta tratar."),
        Entry(code: "E0038", title: "Trait incompatível com dyn",
              text: "Nem toda trait pode virar um trait object (`dyn Trait`). Métodos genéricos, funções associadas sem `self` ou métodos que devolvem `Self` por valor impedem montar a vtable. Remova o requisito de `Self`/`Sized`, acrescente `where Self: Sized` no método específico ou devolva `Box<dyn Trait>`."),
        Entry(code: "E0046", title: "Falta um método da trait",
              text: "Um `impl Trait for Tipo` precisa escrever todos os métodos da trait que não têm corpo padrão. A mensagem diz quais faltam; copie a assinatura deles da declaração da trait."),
        Entry(code: "E0061", title: "Número errado de argumentos",
              text: "A função foi chamada com mais ou menos argumentos do que a assinatura pede. Rust não tem argumentos opcionais nem valores padrão: confira a declaração com `fn` e passe exatamente o que ela lista."),
        Entry(code: "E0063", title: "Falta um campo da struct",
              text: "Toda instância de uma struct precisa dar valor a todos os campos. Acrescente o campo que a mensagem cita, ou use `..outra` no fim para copiar os campos que faltam de outra instância."),
        Entry(code: "E0072", title: "Tipo recursivo de tamanho infinito",
              text: "Um tipo que contém a si mesmo direto teria tamanho infinito. Guarde a parte recursiva atrás de um ponteiro, que tem tamanho fixo: `Box<T>`, ou `Option<Box<T>>` quando ela pode faltar."),
        Entry(code: "E0106", title: "Falta o tempo de vida",
              text: "Uma função devolve (ou uma struct guarda) uma referência, e o compilador não tem como saber de qual entrada ela vem. Anote com um tempo de vida (`fn f<'a>(x: &'a str) -> &'a str`) ou devolva um valor com dono, como `String`."),
        Entry(code: "E0133", title: "Operação exige bloco unsafe",
              text: "Desreferenciar um ponteiro cru (`*const T` ou `*mut T`) ou chamar uma `unsafe fn` envolve invariantes que o compilador não consegue provar sozinho. Garanta as pré-condições (ponteiro válido, alinhado e sem aliasing ilegal), documente num comentário `// SAFETY:` e envolva apenas o trecho mínimo em `unsafe { … }`."),
        Entry(code: "E0277", title: "O tipo não implementa a trait pedida",
              text: "Algum código exige uma capacidade (somar, imprimir com `{}`, comparar, converter um erro) que o tipo não tem. Para imprimir uma struct, use `{:?}` com `#[derive(Debug)]` ou implemente `fmt::Display`; para somar tipos diferentes, converta um deles com `as`. Com o `?`, a função precisa devolver `Result` ou `Option`, e o erro precisa ter um `From` para o tipo de erro dela."),
        Entry(code: "E0282", title: "O compilador não conseguiu deduzir o tipo",
              text: "Não há informação suficiente para inferir o tipo, como num `let v = Vec::new();` que nunca recebe nada, ou num `parse()` sem destino. Anote o tipo: `let v: Vec<i32> = Vec::new();` ou `\"42\".parse::<i32>()`."),
        Entry(code: "E0308", title: "Tipos incompatíveis",
              text: "O valor tem um tipo e o lugar espera outro. Causas comuns: um `;` no fim da última expressão de uma função (ela passa a devolver `()`), um `if` sem `else` usado como valor, ou `i32` onde se espera `u32`. Rust não converte números sozinho: use `as`."),
        Entry(code: "E0369", title: "Operador sem implementação para o tipo",
              text: "Um operador como `+` ou `==` foi usado com tipos que não o definem. Duas `String` não se somam direto: `s1 + &s2` (a primeira é consumida) ou `format!(\"{s1}{s2}\")`."),
        Entry(code: "E0373", title: "A closure pode viver mais que a função",
              text: "A closure pega emprestado algo da função, mas pode continuar existindo depois que ela termina, como numa thread. Escreva `move` antes das barras para a closure tomar a posse do que usa."),
        Entry(code: "E0381", title: "Variável usada sem valor",
              text: "Uma variável foi declarada e lida antes de receber valor em todos os caminhos. Rust não tem valor padrão implícito: inicialize na declaração ou garanta que todo `if` e todo `match` atribua algo."),
        Entry(code: "E0382", title: "Uso depois de mover",
              text: "O valor foi **movido** para outra variável ou para uma função, e o nome antigo deixou de valer. Tipos como `String` e `Vec` têm um dono só. Empreste com `&` se quem recebe só precisa ler, ou faça uma cópia explícita com `.clone()`."),
        Entry(code: "E0384", title: "Atribuição dupla a uma variável imutável",
              text: "Variáveis em Rust são imutáveis por padrão. Para mudar o valor, declare com `let mut`. Se a ideia era um valor novo com o mesmo nome, use outro `let` (sombreamento)."),
        Entry(code: "E0425", title: "Nome não encontrado",
              text: "O nome não existe neste escopo: erro de digitação, variável declarada dentro de um bloco `{}` que já fechou, ou função de outro módulo sem `use`."),
        Entry(code: "E0499", title: "Dois empréstimos mutáveis ao mesmo tempo",
              text: "Só pode existir **uma** referência `&mut` a um valor por vez. Termine de usar a primeira antes de criar a segunda; o empréstimo acaba no último uso, não no fim do bloco."),
        Entry(code: "E0502", title: "Empréstimo mutável e compartilhado misturados",
              text: "Enquanto existe uma referência `&` em uso, não dá para criar uma `&mut` (e vice-versa). Exemplo clássico: guardar `&v[0]` e depois dar `v.push(...)`, que pode realocar o vetor e deixar a referência apontando para memória liberada."),
        Entry(code: "E0505", title: "Mover um valor emprestado",
              text: "Há uma referência ao valor ainda em uso, e o código tenta movê-lo. O dono não pode entregar o valor enquanto alguém está com ele emprestado. Use a referência antes de mover, ou clone."),
        Entry(code: "E0507", title: "Mover de dentro de uma referência",
              text: "Pela referência dá para ler, não para tirar o valor do dono. Clone o campo (`.clone()`), troque por outro com `std::mem::take`, ou trabalhe com uma referência ao campo (`&x.campo`)."),
        Entry(code: "E0603", title: "Item privado",
              text: "O item existe, mas é privado no módulo dele: só o próprio módulo e os de dentro o enxergam. Se ele deve ser usado de fora, declare-o com `pub`; se não, use a função pública que o módulo oferece."),
        Entry(code: "E0596", title: "Empréstimo mutável de algo imutável",
              text: "Para emprestar com `&mut`, a variável dona precisa ser `let mut`, e um parâmetro precisa ser declarado como `&mut T`."),
        Entry(code: "E0597", title: "O valor não vive o bastante",
              text: "Uma referência aponta para um valor que é destruído no fim do escopo dele, antes de a referência deixar de ser usada. Faça o valor viver mais (declare fora do bloco) ou guarde uma cópia com dono."),
        Entry(code: "E0599", title: "Método não encontrado",
              text: "O tipo não tem esse método: erro de digitação, método de outro tipo (`len()` existe em `String` e `Vec`, não em números), ou trait que define o método fora de escopo sem `use`."),
        Entry(code: "E0616", title: "Campo privado",
              text: "O campo da struct é privado, mesmo que a struct seja `pub`: de fora do módulo, ele não pode ser lido nem escrito. Use um método do tipo (muitas vezes com o mesmo nome, como `saldo()`), ou marque o campo com `pub` se ele pode mesmo ser mexido de fora."),
        Entry(code: "E0624", title: "Método privado",
              text: "O método existe, mas foi declarado sem `pub` dentro do `impl`, e só o módulo do tipo pode chamá-lo. Ponha `pub` antes do `fn` se ele faz parte do que o tipo oferece."),
        Entry(code: "E0716", title: "Valor temporário destruído enquanto emprestado",
              text: "Uma referência foi tirada de um valor temporário (o resultado de uma chamada, por exemplo) que morre no fim da instrução. Guarde o valor numa variável com `let` antes de emprestar."),
    ].map { ($0.code, $0) })

    static let english: [String: Entry] = Dictionary(uniqueKeysWithValues: [
        Entry(code: "E0004", title: "match does not cover every case",
              text: "A `match` has to handle every possible value. The message lists what was left out: add an arm for each missing variant, or a `_ => …` if the remaining cases don't matter. Prefer listing an enum's variants: when a new one appears, the compiler points to every place that needs to handle it."),
        Entry(code: "E0038", title: "Trait is not dyn-compatible",
              text: "Not every trait can become a trait object (`dyn Trait`). Generic methods, associated functions without `self`, or methods returning `Self` by value prevent building a vtable. Remove the `Self`/`Sized` requirement, add `where Self: Sized` to that method, or return `Box<dyn Trait>`."),
        Entry(code: "E0046", title: "A trait method is missing",
              text: "An `impl Trait for Type` has to write every method of the trait that has no default body. The message says which ones are missing; copy their signatures from the trait declaration."),
        Entry(code: "E0061", title: "Wrong number of arguments",
              text: "The function was called with more or fewer arguments than its signature asks for. Rust has no optional arguments or default values: check the `fn` declaration and pass exactly what it lists."),
        Entry(code: "E0063", title: "A struct field is missing",
              text: "Every instance of a struct has to give a value to every field. Add the field the message names, or end with `..other` to copy the missing fields from another instance."),
        Entry(code: "E0072", title: "Recursive type with infinite size",
              text: "A type that contains itself directly would have infinite size. Put the recursive part behind a pointer, which has a fixed size: `Box<T>`, or `Option<Box<T>>` when it can be absent."),
        Entry(code: "E0106", title: "Missing lifetime",
              text: "A function returns (or a struct holds) a reference, and the compiler cannot tell which input it comes from. Annotate it with a lifetime (`fn f<'a>(x: &'a str) -> &'a str`) or return an owned value, such as `String`."),
        Entry(code: "E0133", title: "Operation requires an unsafe block",
              text: "Dereferencing a raw pointer (`*const T` or `*mut T`) or calling an `unsafe fn` depends on invariants the compiler cannot prove on its own. Verify the preconditions (valid, aligned pointer without aliasing violations), document them in a `// SAFETY:` comment and wrap only the minimal operation in `unsafe { … }`."),
        Entry(code: "E0277", title: "The type does not implement the required trait",
              text: "Some code needs an ability (adding, printing with `{}`, comparing, converting an error) that the type doesn't have. To print a struct, use `{:?}` with `#[derive(Debug)]` or implement `fmt::Display`; to add different number types, convert one of them with `as`. With `?`, the function has to return `Result` or `Option`, and the error needs a `From` into the function's error type."),
        Entry(code: "E0282", title: "The compiler could not infer the type",
              text: "There isn't enough information to infer the type, as in a `let v = Vec::new();` that never receives anything, or a `parse()` with no target. Annotate the type: `let v: Vec<i32> = Vec::new();` or `\"42\".parse::<i32>()`."),
        Entry(code: "E0308", title: "Mismatched types",
              text: "The value has one type and the place expects another. Common causes: a `;` after the last expression of a function (it then returns `()`), an `if` without `else` used as a value, or `i32` where `u32` is expected. Rust doesn't convert numbers on its own: use `as`."),
        Entry(code: "E0369", title: "Operator not implemented for the type",
              text: "An operator such as `+` or `==` was used with types that don't define it. Two `String`s can't be added directly: `s1 + &s2` (the first one is consumed) or `format!(\"{s1}{s2}\")`."),
        Entry(code: "E0373", title: "The closure may outlive the function",
              text: "The closure borrows something from the function, but it may keep existing after the function returns, as in a thread. Write `move` before the bars so the closure takes ownership of what it uses."),
        Entry(code: "E0381", title: "Variable used before it has a value",
              text: "A variable was declared and read before it got a value on every path. Rust has no implicit default value: initialize it in the declaration, or make sure every `if` and every `match` assigns something."),
        Entry(code: "E0382", title: "Use after move",
              text: "The value was **moved** to another variable or into a function, and the old name is no longer valid. Types like `String` and `Vec` have a single owner. Borrow with `&` if the receiver only needs to read, or make an explicit copy with `.clone()`."),
        Entry(code: "E0384", title: "Assigning twice to an immutable variable",
              text: "Variables in Rust are immutable by default. To change the value, declare it with `let mut`. If you meant a new value under the same name, use another `let` (shadowing)."),
        Entry(code: "E0425", title: "Name not found",
              text: "The name doesn't exist in this scope: a typo, a variable declared inside a `{}` block that has already closed, or a function from another module without `use`."),
        Entry(code: "E0499", title: "Two mutable borrows at the same time",
              text: "There can be only **one** `&mut` reference to a value at a time. Finish using the first one before creating the second; a borrow ends at its last use, not at the end of the block."),
        Entry(code: "E0502", title: "Mutable and shared borrows mixed",
              text: "While a `&` reference is in use, you can't create a `&mut` (and vice versa). The classic example: keeping `&v[0]` and then calling `v.push(...)`, which may reallocate the vector and leave the reference pointing to freed memory."),
        Entry(code: "E0505", title: "Moving a borrowed value",
              text: "A reference to the value is still in use, and the code tries to move it. The owner can't hand the value over while someone is borrowing it. Use the reference before the move, or clone."),
        Entry(code: "E0507", title: "Moving out of a reference",
              text: "Through a reference you can read, but not take the value away from its owner. Clone the field (`.clone()`), swap it for another value with `std::mem::take`, or work with a reference to the field (`&x.field`)."),
        Entry(code: "E0603", title: "Private item",
              text: "The item exists, but it is private to its module: only that module and the ones inside it can see it. If it is meant to be used from outside, declare it `pub`; if not, use the public function the module offers."),
        Entry(code: "E0596", title: "Mutable borrow of something immutable",
              text: "To borrow with `&mut`, the owning variable has to be `let mut`, and a parameter has to be declared as `&mut T`."),
        Entry(code: "E0597", title: "The value does not live long enough",
              text: "A reference points to a value that is dropped at the end of its scope, before the reference stops being used. Make the value live longer (declare it outside the block) or keep an owned copy."),
        Entry(code: "E0599", title: "Method not found",
              text: "The type has no such method: a typo, a method of another type (`len()` exists on `String` and `Vec`, not on numbers), or a trait that defines the method is out of scope without `use`."),
        Entry(code: "E0616", title: "Private field",
              text: "The struct's field is private, even if the struct is `pub`: from outside the module it can't be read or written. Use a method of the type (often with the same name, like `balance()`), or mark the field `pub` if it really may be changed from outside."),
        Entry(code: "E0624", title: "Private method",
              text: "The method exists, but it was declared without `pub` inside the `impl`, and only the type's module can call it. Put `pub` before the `fn` if it is part of what the type offers."),
        Entry(code: "E0716", title: "Temporary value dropped while borrowed",
              text: "A reference was taken from a temporary value (the result of a call, for example) that dies at the end of the statement. Store the value in a variable with `let` before borrowing it."),
    ].map { ($0.code, $0) })
}
