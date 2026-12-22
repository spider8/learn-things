## Coleções que crescem

Arrays têm tamanho fixo, decidido na compilação. As coleções da biblioteca padrão guardam os itens no heap e crescem enquanto o programa roda. Este capítulo cobre as três que aparecem em quase todo programa: `Vec`, para uma lista de itens; `String`, que já apareceu muito e tem detalhes que faltam; e `HashMap`, para achar um valor pela chave.

## Vec

Um `Vec<T>` é uma lista de itens do mesmo tipo `T`. Cria-se vazio, com `Vec::new()`, ou já com itens, com a macro `vec!`:

```rust
let mut tarefas: Vec<String> = Vec::new();
tarefas.push(String::from("lavar a louça"));
tarefas.push(String::from("regar as plantas"));

let mut notas = vec![7, 9, 4];
notas.push(10);
println!("{} tarefas, {} notas: {notas:?}", tarefas.len(), notas.len());
```

A anotação em `tarefas` diz o tipo, mas aqui o compilador o deduziria pelos `push`. Ela só é obrigatória quando nada no resto do código diz o que o `Vec` vazio vai guardar. Com `vec![7, 9, 4]`, o compilador deduz `Vec<i32>`.

Por dentro, um `Vec` é como um `String`: na pilha, ponteiro, `len` e `cap`; no heap, os itens lado a lado. O `cap` é o espaço já reservado. Enquanto `len` não passa dele, um `push` só escreve no próximo espaço livre. Quando passa, o `Vec` reserva um pedaço maior, copia os itens e devolve o antigo, como o capítulo de empréstimos mostrou. Quem já sabe quantos itens vêm pode reservar o espaço de uma vez, com `Vec::with_capacity(4)`. No desenho, `_` é um espaço reservado e ainda vazio:

```memoria
--- `Vec::with_capacity(4)` depois de três `push`
main
  notas: -> a  len 3, cap 4
heap
  a: [7 9 4 _]
--- depois do quarto `push`: coube no espaço reservado
main
  notas: -> a  len 4, cap 4
heap
  a: [7 9 4 10]
```

## Ler um item do Vec

Há dois jeitos, e a diferença importa:

```rust
let notas = vec![7, 9, 4];
let segunda = notas[1];          // 9
let talvez = notas.get(1);       // Some(9)
let fora = notas.get(10);        // None
println!("{segunda} {talvez:?} {fora:?}");
```

`notas[10]` entra em pânico, como num array. `get` devolve um `Option`, e o caso em que o item não existe vira um `None` para tratar. Use o índice quando um item fora do lugar seria um defeito do programa, e `get` quando a posição vem de fora e pode mesmo não existir.

## Percorrer um Vec

O `for` percorre um `Vec` de três jeitos, conforme o que se faz com os itens:

```rust
let mut precos = vec![10, 25, 40];

for p in &precos {          // só lê: p é &i32
    print!("{p} ");
}
println!();

for p in &mut precos {      // altera: p é &mut i32
    *p += 5;
}
println!("{precos:?}");

for p in precos {           // consome: p é i32, e precos deixa de valer
    print!("{p} ");
}
println!();
```

O `*p` é a *desreferência*: `p` é uma referência, e `*p` é o valor para onde ela aponta. Para ler, o Rust costuma pôr o `*` sozinho; para atribuir por uma `&mut`, ele precisa estar escrito.

Um `Vec` guarda itens de um tipo só. Para uma lista que mistura formas, use um enum com uma variante por forma: `Vec<Pagamento>` guarda pagamentos em dinheiro, Pix e cartão juntos.

## String por dentro

Um `String` é um `Vec<u8>` com uma promessa: os bytes formam UTF-8 válido. Por isso o tamanho é em bytes, e uma letra acentuada ocupa mais de um:

```rust,playground
let palavra = String::from("ação");
println!("{} bytes", palavra.len());
println!("{} letras", palavra.chars().count());
for c in palavra.chars() {
    print!("[{c}]");
}
println!();
```

`chars()` percorre os caracteres, cada um um `char`, que no texto ocupa de 1 a 4 bytes. `bytes()` percorre os bytes. Para juntar textos, há três ferramentas:

```rust
let mut saudacao = String::from("bom");
saudacao.push_str(" dia");          // acrescenta uma &str
saudacao.push('!');                 // acrescenta um char

let nome = String::from("Ana");
let frase = saudacao + ", " + &nome;  // saudacao é movida para frase
println!("{frase}");

let outra = format!("{nome} chegou às {}h", 9);  // não move nada
println!("{outra}");
```

O `+` toma a posse do `String` da esquerda e acrescenta uma `&str` da direita, por isso o `&nome`. Depois dele, `saudacao` não vale mais. Para juntar vários pedaços sem pensar em quem é movido, o `format!` é mais claro.

## HashMap

Um `HashMap<K, V>` guarda pares de chave e valor e acha o valor de uma chave sem percorrer tudo. Ele não está no *prelúdio*, o conjunto de nomes que todo arquivo Rust enxerga sem pedir, então precisa de um `use`:

```rust
use std::collections::HashMap;

fn main() {
    let mut estoque: HashMap<String, u32> = HashMap::new();
    estoque.insert(String::from("banana"), 12);
    estoque.insert(String::from("maçã"), 5);
    estoque.insert(String::from("banana"), 20);   // substitui o 12

    match estoque.get("banana") {
        Some(qtd) => println!("bananas: {qtd}"),
        None => println!("sem bananas"),
    }
    println!("{:?}", estoque.get("uva"));
    println!("{} produtos", estoque.len());
}
```

`get` devolve `Option<&V>`, porque a chave pode não estar lá. Repare que dá para procurar uma chave `String` com uma `&str`: `get("banana")`.

O caso mais comum é atualizar um valor que talvez ainda não exista, como ao contar ocorrências. O método `entry` devolve o lugar da chave, e `or_insert` põe um valor inicial se ele estiver vazio, devolvendo uma `&mut` para o valor:

```rust
use std::collections::HashMap;

fn main() {
    let texto = "o rato roeu a roupa do rei de roma o rato";
    let mut contagem: HashMap<&str, u32> = HashMap::new();
    for palavra in texto.split_whitespace() {
        *contagem.entry(palavra).or_insert(0) += 1;
    }
    let mut pares: Vec<_> = contagem.iter().collect();
    pares.sort();
    println!("{pares:?}");
}
```

A última parte existe por um motivo: **a ordem de um `HashMap` não é definida**. Percorrer o mesmo mapa duas vezes no mesmo programa dá a mesma ordem, mas outra execução pode dar outra. Para mostrar o resultado sempre igual, junte os pares num `Vec` e ordene. O `Vec<_>` deixa o compilador deduzir o tipo dos itens, `(&&str, &u32)`, e o `collect` junta o que o `iter` percorre; os dois voltam no capítulo de iteradores.

## Resumo

- `Vec<T>`: lista que cresce. Índice para o que tem de existir, `get` para o que pode faltar.
- `for x in &v` lê, `for x in &mut v` altera com `*x`, `for x in v` consome.
- `String`: UTF-8 em bytes. `len` conta bytes, `chars` percorre letras, `format!` junta sem mover.
- `HashMap<K, V>`: valor pela chave, `get` devolve `Option`, `entry(...).or_insert(...)` para contar e acumular. Sem ordem definida.
