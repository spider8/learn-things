## Um valor entre algumas possibilidades

Uma struct diz que um valor tem **isto e aquilo**: nome e email e acessos. Um **enum** diz que um valor é **isto ou aquilo**: uma entre algumas variantes, que você lista.

```rust
#[derive(Debug)]
enum Suit {
    Hearts,
    Spades,
    Diamonds,
    Clubs,
}

fn main() {
    let card = Suit::Diamonds;
    println!("{card:?}");
    # let _ = [Suit::Hearts, Suit::Spades, Suit::Clubs];
}
```

Até aqui, parece a lista de constantes de outras linguagens. A diferença é que cada variante pode carregar dados, e cada uma os seus:

```rust,ignore
enum Payment {
    Cash,
    Transfer { email: String },
    Card { last_digits: u16, installments: u8 },
}

let purchases = [
    Payment::Cash,
    Payment::Transfer { email: String::from("ana@exemplo.com") },
    Payment::Card { last_digits: 4242, installments: 3 },
];
```

Com structs, isso pediria três tipos e um jeito de dizer que um pagamento é um deles. Com o enum, `Payment` é um tipo só, e o compilador sabe que um valor dele é exatamente uma das três formas, com os dados daquela forma e nenhum outro. Não existe um pagamento em dinheiro com número de cartão.

## match

Para usar um enum, é preciso saber qual variante ele é. O `match` compara um valor com uma lista de padrões e roda o braço do primeiro que servir:

```rust,playground
enum Payment {
    Cash,
    Transfer { email: String },
    Card { last_digits: u16, installments: u8 },
}

fn describe(p: &Payment) -> String {
    match p {
        Payment::Cash => String::from("em dinheiro"),
        Payment::Transfer { email } => format!("Pix para {email}"),
        Payment::Card { last_digits, installments: 1 } => format!("cartão {last_digits}, à vista"),
        Payment::Card { last_digits, installments } => format!("cartão {last_digits}, em {installments}x"),
    }
}

fn main() {
    println!("{}", describe(&Payment::Cash));
    println!("{}", describe(&Payment::Transfer { email: String::from("bia@x.com") }));
    println!("{}", describe(&Payment::Card { last_digits: 4242, installments: 1 }));
    println!("{}", describe(&Payment::Card { last_digits: 1881, installments: 6 }));
}
```

Repare em três coisas. O padrão `Transfer { email }` cria uma variável `email` com o dado da variante, pronta para o braço usar. Um padrão pode exigir um valor, como `installments: 1`, e a ordem dos braços importa: o cartão à vista vem antes do caso geral. E o `match` é uma expressão, como o `if`: todos os braços devolvem um `String`, e o `match` inteiro vale o braço que rodou.

```figure match-funnel
O valor desce pelos braços e para no primeiro que serve.
```

O `match` precisa cobrir **todas** as possibilidades. Esquecer uma variante é erro de compilação:

```rust,compile_fail,E0004
enum Light {
    Green,
    Yellow,
    Red,
}

fn can_go(l: Light) -> bool {
    match l {
        Light::Green => true,
        Light::Red => false,
    }
}

fn main() {
    println!("{}", can_go(Light::Yellow));
}
```

O E0004 diz *non-exhaustive patterns: `Light::Yellow` not covered*. Essa é a grande vantagem do enum. Quando alguém acrescentar uma variante daqui a seis meses, todo `match` que não sabe tratar dela para de compilar, e o compilador lista onde. Em linguagens em que a variante é um número ou um texto, o caso novo cai em silêncio no `else`.

Quando os casos restantes não importam, `_` é o padrão que aceita qualquer coisa:

```rust
let score = 7;
let grade = match score {
    10 => "excelente",
    7..=9 => "bom",
    5 | 6 => "regular",
    _ => "insuficiente",
};
println!("{grade}");
```

O `match` funciona com qualquer valor, não só enums: aqui, um intervalo `7..=9` e duas opções com `|`. Sem o `_`, este também seria E0004, porque um `i32` tem muitos outros valores.

Um padrão ainda pode fazer duas coisas: dar nome ao valor que passou por ele, com `@`, e exigir uma condição, com um `if` depois do padrão, a *guarda*:

```rust
let code = 404;
let answer = match code {
    200 | 201 | 204 => String::from("deu certo"),
    n @ 400..=499 => format!("erro {n}, de quem pediu"),
    n if n >= 500 => format!("erro {n}, do servidor"),
    _ => String::from("outra coisa"),
};
println!("{answer}");
println!("{}", matches!(code, 500..=599));   // false
```

O compilador não conta com as guardas para saber se tudo foi coberto, porque a condição só se conhece rodando. Por isso o `_` continua necessário aqui. E quando a única pergunta é se o valor serve num padrão, a macro `matches!` responde com um `bool`.

## Option: um valor que pode não existir

Rust não tem `null`. Um valor que pode faltar é escrito com um enum da biblioteca padrão, que é assim:

```rust,ignore
enum Option<T> {
    None,
    Some(T),
}
```

O `<T>` quer dizer que ele serve para qualquer tipo: `Option<i32>`, `Option<String>`, `Option<&str>`. `Some` e `None` são tão usados que dispensam o `Option::` na frente. Muitas funções da biblioteca devolvem `Option`. Procurar um item pode não achar, e pegar o primeiro de uma lista vazia não tem o que devolver:

```rust
let scores = [7, 9, 4];
let empty: [i32; 0] = [];
println!("{:?}", scores.first());
println!("{:?}", empty.first());
println!("{:?}", "banana".find('n'));
println!("{:?}", "banana".find('z'));
```

O ganho em relação ao `null` é que `Option<i32>` **não é** um `i32`. Não dá para usar o valor sem antes tratar o caso em que ele falta:

```rust,compile_fail,E0369
let maybe: Option<i32> = Some(5);
let total = maybe + 1;
println!("{total}");
```

O E0369 diz que `+` não se aplica a `Option<i32>`. O erro que em outras linguagens apareceria rodando, quando o valor fosse nulo, aqui aparece antes. Para chegar ao número, use `match`:

```rust
fn double(maybe: Option<i32>) -> Option<i32> {
    match maybe {
        Some(n) => Some(n * 2),
        None => None,
    }
}

fn main() {
    println!("{:?} {:?}", double(Some(21)), double(None));
}
```

## if let e let else

Quando só um caso interessa, um `match` com `_ => ()` é longo demais. O `if let` testa um padrão só:

```rust
let first_letter = "ferrugem".chars().next();
if let Some(letter) = first_letter {
    println!("começa com {letter}");
} else {
    println!("texto vazio");
}
```

E o `let else` faz o contrário: pega o valor do padrão ou sai da função. É o jeito de tratar o caso ruim logo no começo e seguir com o valor na mão:

```rust
fn describe_start(values: &[i32]) -> String {
    let Some(first) = values.first() else {
        return String::from("lista vazia");
    };
    format!("o primeiro é {first}")
}

fn main() {
    println!("{}", describe_start(&[4, 8]));
    println!("{}", describe_start(&[]));
}
```

O bloco do `else` precisa sair dali, com `return`, `break`, `continue` ou um `panic!`: depois do `let else`, `first` tem de existir.

O mesmo teste também move um laço. O `while let` repete enquanto o padrão servir, e é o jeito de esvaziar uma lista, porque `pop` tira o último item e devolve `None` quando não há mais nenhum:

```rust
let mut stack = vec![1, 2, 3];
while let Some(top) = stack.pop() {
    print!("{top} ");   // 3 2 1
}
println!();
```

## Um padrão também move

Um padrão que dá nome a um dado segue as regras de posse. Quando o `match` ou o `if let` recebe a própria variável, o dado é movido para o nome novo:

```rust,compile_fail,E0382
let name: Option<String> = Some(String::from("Ana"));
if let Some(n) = name {
    println!("olá, {n}");
}
println!("{name:?}");
```

O E0382 diz *borrow of partially moved value: `name`*. O texto saiu de dentro do `Option`, `n` virou o dono, e no fim do `if let` ele foi descartado. Em `describe`, no começo do capítulo, isso não acontece porque o `match` recebe uma referência, e `email` é uma referência também. A saída é a mesma aqui: `if let Some(n) = &name` só olha. Quando uma função pede um `Option<&str>` e você tem um `Option<String>`, `name.as_deref()` faz essa troca.

Às vezes o que se quer é tirar o valor, mas deixando a variável em ordem. O `take` faz isso: leva o que havia e põe `None` no lugar.

```rust
let mut name = Some(String::from("Ana"));
let taken = name.take();
println!("{taken:?} {name:?}");   // Some("Ana") None
```

Ele é a saída quando o `Option` está dentro de uma struct a que você só tem acesso por `&mut`, como o próximo nó de uma lista ligada: mover o campo de lá é o E0507, porque deixaria um buraco.

## Métodos de Option

Para os casos mais comuns, há métodos que evitam escrever o `match`:

```rust
let found: Option<i32> = Some(3);
let missing: Option<i32> = None;
println!("{}", found.unwrap_or(0));       // 3
println!("{}", missing.unwrap_or(0));      // 0, um valor padrão
println!("{}", found.is_some());          // true
println!("{:?}", found.map(|n| n * 10));  // Some(30)
```

O `map` recebe uma *closure*, uma função curta escrita no lugar: `|n| n * 10` recebe `n` e devolve `n * 10`. Elas têm um capítulo próprio adiante.

Quando o passo seguinte também pode não ter resposta, o `map` daria um `Option` dentro de outro, e o certo é o `and_then`. Numa função que devolve `Option`, o operador `?` faz o mesmo com menos símbolos: tira o valor do `Some`, ou sai da função devolvendo `None`.

```rust
fn first_digit(text: &str) -> Option<u32> {
    let letter = text.chars().next()?;   // sem letra, a função acaba aqui
    letter.to_digit(10)
}

fn main() {
    println!("{:?} {:?} {:?}", first_digit("7 de ouros"), first_digit("ás"), first_digit(""));
    println!("{:?}", "7 de ouros".chars().next().and_then(|letter| letter.to_digit(10)));
}
```

E há o `unwrap()`, que tira o valor do `Some` e entra em pânico no `None`. Ele é útil em exemplos e testes, quando o `None` seria um erro do próprio programa. Num código que trata dados de fora, cada `unwrap` é um pânico esperando o dia em que o dado faltar.

```rust,should_panic
let empty: Vec<i32> = Vec::new();
let largest = empty.iter().max().unwrap();
println!("{largest}");
```

## Um enum na memória

Um valor de um enum pode ter formas de tamanhos diferentes, e o tipo precisa de um tamanho só, conhecido ao compilar. A solução é guardar duas coisas: um número pequeno que diz qual variante é, o *discriminante* ou etiqueta, e espaço para os dados da **maior** variante. As menores não economizam nada: o que elas não usam fica lá, vazio.

A etiqueta nem sempre precisa de um lugar próprio. Muitos tipos têm valores impossíveis: um `bool` só pode ser 0 ou 1, uma referência nunca é o endereço zero. O compilador usa um desses valores para dizer "é a outra variante", e a etiqueta sai de graça. O nome disso é *niche*, uma brecha:

```figure enum-layout
Troque o tipo e o valor: onde fica a informação de qual variante é.
```

`Box`, que aparece na figura, é um ponteiro para um valor no heap, e tem um capítulo adiante. Para ele, para as referências e para poucos outros tipos, a biblioteca padrão garante que o `Option` tem o mesmo tamanho do valor; os outros casos da figura são o que este `rustc` faz, e podem mudar. O resultado prático é que um `Option<&T>` custa o mesmo que um ponteiro que pode ser nulo em C, com a diferença de que o compilador não deixa você esquecer do `None`.
