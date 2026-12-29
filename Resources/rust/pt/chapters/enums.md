## Um valor entre algumas possibilidades

Uma struct diz que um valor tem **isto e aquilo**: nome e email e acessos. Um **enum** diz que um valor é **isto ou aquilo**: uma entre algumas variantes, que você lista.

```rust
#[derive(Debug)]
enum Naipe {
    Copas,
    Espadas,
    Ouros,
    Paus,
}

fn main() {
    let carta = Naipe::Ouros;
    println!("{carta:?}");
    # let _ = [Naipe::Copas, Naipe::Espadas, Naipe::Paus];
}
```

Até aqui, parece a lista de constantes de outras linguagens. A diferença é que cada variante pode carregar dados, e cada uma os seus:

```rust,ignore
enum Pagamento {
    Dinheiro,
    Pix { chave: String },
    Cartao { final_do_numero: u16, parcelas: u8 },
}

let compras = [
    Pagamento::Dinheiro,
    Pagamento::Pix { chave: String::from("ana@exemplo.com") },
    Pagamento::Cartao { final_do_numero: 4242, parcelas: 3 },
];
```

Com structs, isso pediria três tipos e um jeito de dizer que um pagamento é um deles. Com o enum, `Pagamento` é um tipo só, e o compilador sabe que um valor dele é exatamente uma das três formas, com os dados daquela forma e nenhum outro. Não existe um pagamento em dinheiro com número de cartão.

## match

Para usar um enum, é preciso saber qual variante ele é. O `match` compara um valor com uma lista de padrões e roda o braço do primeiro que servir:

```rust,playground
enum Pagamento {
    Dinheiro,
    Pix { chave: String },
    Cartao { final_do_numero: u16, parcelas: u8 },
}

fn descrever(p: &Pagamento) -> String {
    match p {
        Pagamento::Dinheiro => String::from("em dinheiro"),
        Pagamento::Pix { chave } => format!("Pix para {chave}"),
        Pagamento::Cartao { final_do_numero, parcelas: 1 } => format!("cartão {final_do_numero}, à vista"),
        Pagamento::Cartao { final_do_numero, parcelas } => format!("cartão {final_do_numero}, em {parcelas}x"),
    }
}

fn main() {
    println!("{}", descrever(&Pagamento::Dinheiro));
    println!("{}", descrever(&Pagamento::Pix { chave: String::from("bia@x.com") }));
    println!("{}", descrever(&Pagamento::Cartao { final_do_numero: 4242, parcelas: 1 }));
    println!("{}", descrever(&Pagamento::Cartao { final_do_numero: 1881, parcelas: 6 }));
}
```

Repare em três coisas. O padrão `Pix { chave }` cria uma variável `chave` com o dado da variante, pronta para o braço usar. Um padrão pode exigir um valor, como `parcelas: 1`, e a ordem dos braços importa: o cartão à vista vem antes do caso geral. E o `match` é uma expressão, como o `if`: todos os braços devolvem um `String`, e o `match` inteiro vale o braço que rodou.

```figure match-funnel
O valor desce pelos braços e para no primeiro que serve.
```

O `match` precisa cobrir **todas** as possibilidades. Esquecer uma variante é erro de compilação:

```rust,compile_fail,E0004
enum Sinal {
    Verde,
    Amarelo,
    Vermelho,
}

fn pode_passar(s: Sinal) -> bool {
    match s {
        Sinal::Verde => true,
        Sinal::Vermelho => false,
    }
}

fn main() {
    println!("{}", pode_passar(Sinal::Amarelo));
}
```

O E0004 diz *non-exhaustive patterns: `Sinal::Amarelo` not covered*. Essa é a grande vantagem do enum. Quando alguém acrescentar uma variante daqui a seis meses, todo `match` que não sabe tratar dela para de compilar, e o compilador lista onde. Em linguagens em que a variante é um número ou um texto, o caso novo cai em silêncio no `else`.

Quando os casos restantes não importam, `_` é o padrão que aceita qualquer coisa:

```rust
let nota = 7;
let conceito = match nota {
    10 => "excelente",
    7..=9 => "bom",
    5 | 6 => "regular",
    _ => "insuficiente",
};
println!("{conceito}");
```

O `match` funciona com qualquer valor, não só enums: aqui, um intervalo `7..=9` e duas opções com `|`. Sem o `_`, este também seria E0004, porque um `i32` tem muitos outros valores.

Um padrão ainda pode fazer duas coisas: dar nome ao valor que passou por ele, com `@`, e exigir uma condição, com um `if` depois do padrão, a *guarda*:

```rust
let codigo = 404;
let resposta = match codigo {
    200 | 201 | 204 => String::from("deu certo"),
    n @ 400..=499 => format!("erro {n}, de quem pediu"),
    n if n >= 500 => format!("erro {n}, do servidor"),
    _ => String::from("outra coisa"),
};
println!("{resposta}");
println!("{}", matches!(codigo, 500..=599));   // false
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
let notas = [7, 9, 4];
let vazia: [i32; 0] = [];
println!("{:?}", notas.first());
println!("{:?}", vazia.first());
println!("{:?}", "banana".find('n'));
println!("{:?}", "banana".find('z'));
```

O ganho em relação ao `null` é que `Option<i32>` **não é** um `i32`. Não dá para usar o valor sem antes tratar o caso em que ele falta:

```rust,compile_fail,E0369
let talvez: Option<i32> = Some(5);
let total = talvez + 1;
println!("{total}");
```

O E0369 diz que `+` não se aplica a `Option<i32>`. O erro que em outras linguagens apareceria rodando, quando o valor fosse nulo, aqui aparece antes. Para chegar ao número, use `match`:

```rust
fn dobro(talvez: Option<i32>) -> Option<i32> {
    match talvez {
        Some(n) => Some(n * 2),
        None => None,
    }
}

fn main() {
    println!("{:?} {:?}", dobro(Some(21)), dobro(None));
}
```

## if let e let else

Quando só um caso interessa, um `match` com `_ => ()` é longo demais. O `if let` testa um padrão só:

```rust
let primeira_letra = "ferrugem".chars().next();
if let Some(letra) = primeira_letra {
    println!("começa com {letra}");
} else {
    println!("texto vazio");
}
```

E o `let else` faz o contrário: pega o valor do padrão ou sai da função. É o jeito de tratar o caso ruim logo no começo e seguir com o valor na mão:

```rust
fn descrever_inicio(valores: &[i32]) -> String {
    let Some(primeiro) = valores.first() else {
        return String::from("lista vazia");
    };
    format!("o primeiro é {primeiro}")
}

fn main() {
    println!("{}", descrever_inicio(&[4, 8]));
    println!("{}", descrever_inicio(&[]));
}
```

O bloco do `else` precisa sair dali, com `return`, `break`, `continue` ou um `panic!`: depois do `let else`, `primeiro` tem de existir.

O mesmo teste também move um laço. O `while let` repete enquanto o padrão servir, e é o jeito de esvaziar uma lista, porque `pop` tira o último item e devolve `None` quando não há mais nenhum:

```rust
let mut pilha = vec![1, 2, 3];
while let Some(topo) = pilha.pop() {
    print!("{topo} ");   // 3 2 1
}
println!();
```

## Um padrão também move

Um padrão que dá nome a um dado segue as regras de posse. Quando o `match` ou o `if let` recebe a própria variável, o dado é movido para o nome novo:

```rust,compile_fail,E0382
let nome: Option<String> = Some(String::from("Ana"));
if let Some(n) = nome {
    println!("olá, {n}");
}
println!("{nome:?}");
```

O E0382 diz *borrow of partially moved value: `nome`*. O texto saiu de dentro do `Option`, `n` virou o dono, e no fim do `if let` ele foi descartado. Em `descrever`, no começo do capítulo, isso não acontece porque o `match` recebe uma referência, e `chave` é uma referência também. A saída é a mesma aqui: `if let Some(n) = &nome` só olha. Quando uma função pede um `Option<&str>` e você tem um `Option<String>`, `nome.as_deref()` faz essa troca.

Às vezes o que se quer é tirar o valor, mas deixando a variável em ordem. O `take` faz isso: leva o que havia e põe `None` no lugar.

```rust
let mut nome = Some(String::from("Ana"));
let tirado = nome.take();
println!("{tirado:?} {nome:?}");   // Some("Ana") None
```

Ele é a saída quando o `Option` está dentro de uma struct a que você só tem acesso por `&mut`, como o próximo nó de uma lista ligada: mover o campo de lá é o E0507, porque deixaria um buraco.

## Métodos de Option

Para os casos mais comuns, há métodos que evitam escrever o `match`:

```rust
let achou: Option<i32> = Some(3);
let faltou: Option<i32> = None;
println!("{}", achou.unwrap_or(0));       // 3
println!("{}", faltou.unwrap_or(0));      // 0, um valor padrão
println!("{}", achou.is_some());          // true
println!("{:?}", achou.map(|n| n * 10));  // Some(30)
```

O `map` recebe uma *closure*, uma função curta escrita no lugar: `|n| n * 10` recebe `n` e devolve `n * 10`. Elas têm um capítulo próprio adiante.

Quando o passo seguinte também pode não ter resposta, o `map` daria um `Option` dentro de outro, e o certo é o `and_then`. Numa função que devolve `Option`, o operador `?` faz o mesmo com menos símbolos: tira o valor do `Some`, ou sai da função devolvendo `None`.

```rust
fn primeiro_digito(texto: &str) -> Option<u32> {
    let letra = texto.chars().next()?;   // sem letra, a função acaba aqui
    letra.to_digit(10)
}

fn main() {
    println!("{:?} {:?} {:?}", primeiro_digito("7 de ouros"), primeiro_digito("ás"), primeiro_digito(""));
    println!("{:?}", "7 de ouros".chars().next().and_then(|letra| letra.to_digit(10)));
}
```

E há o `unwrap()`, que tira o valor do `Some` e entra em pânico no `None`. Ele é útil em exemplos e testes, quando o `None` seria um erro do próprio programa. Num código que trata dados de fora, cada `unwrap` é um pânico esperando o dia em que o dado faltar.

```rust,should_panic
let vazia: Vec<i32> = Vec::new();
let maior = vazia.iter().max().unwrap();
println!("{maior}");
```

## Um enum na memória

Um valor de um enum pode ter formas de tamanhos diferentes, e o tipo precisa de um tamanho só, conhecido ao compilar. A solução é guardar duas coisas: um número pequeno que diz qual variante é, o *discriminante* ou etiqueta, e espaço para os dados da **maior** variante. As menores não economizam nada: o que elas não usam fica lá, vazio.

A etiqueta nem sempre precisa de um lugar próprio. Muitos tipos têm valores impossíveis: um `bool` só pode ser 0 ou 1, uma referência nunca é o endereço zero. O compilador usa um desses valores para dizer "é a outra variante", e a etiqueta sai de graça. O nome disso é *niche*, uma brecha:

```figure enum-layout
Troque o tipo e o valor: onde fica a informação de qual variante é.
```

`Box`, que aparece na figura, é um ponteiro para um valor no heap, e tem um capítulo adiante. Para ele, para as referências e para poucos outros tipos, a biblioteca padrão garante que o `Option` tem o mesmo tamanho do valor; os outros casos da figura são o que este `rustc` faz, e podem mudar. O resultado prático é que um `Option<&T>` custa o mesmo que um ponteiro que pode ser nulo em C, com a diferença de que o compilador não deixa você esquecer do `None`.
