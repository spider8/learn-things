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

E há o `unwrap()`, que tira o valor do `Some` e entra em pânico no `None`. Ele é útil em exemplos e testes, quando o `None` seria um erro do próprio programa. Num código que trata dados de fora, cada `unwrap` é um pânico esperando o dia em que o dado faltar.

```rust,should_panic
let vazia: Vec<i32> = Vec::new();
let maior = vazia.iter().max().unwrap();
println!("{maior}");
```
