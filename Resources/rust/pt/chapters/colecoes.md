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

Por dentro, um `Vec` é como um `String`: na pilha, ponteiro, `len` e `cap`; no heap, os itens lado a lado. O `cap` é o espaço já reservado. Enquanto há lugar, um `push` só escreve no próximo espaço livre. Quando acaba, o `Vec` pede um bloco maior, e em geral isso quer dizer copiar todos os itens para lá e devolver o antigo, como o capítulo *Referências e empréstimos* mostrou:

```figure vec-growth
Aperte `push` e conte: quase sempre é barato, de vez em quando copia tudo.
```

A capacidade dobra a cada troca: para um `i32`, vai de 0 a 4, 8, 16, 32. É o dobro que deixa a conta barata. Até a lista ter n itens, todas as cópias somadas dão menos de 2n, então cada `push` custa em média um tempo fixo, mesmo que um deles, de vez em quando, copie tudo. Um custo que não depende do tamanho da lista se escreve O(1), e quando ele só vale na média de muitas chamadas se diz *amortizado*. Um custo que cresce junto com a lista é O(n).

A biblioteca garante essa média, e não o número 2, que pode mudar. Quem já sabe quantos itens vêm pode reservar o espaço de uma vez, com `Vec::with_capacity(9)`, e nenhum item muda de lugar.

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
println!("{} caracteres", palavra.chars().count());
for c in palavra.chars() {
    print!("[{c}]");
}
println!();
```

`chars()` percorre os caracteres, cada um um `char`, que no texto ocupa de 1 a 4 bytes e que quase sempre é uma letra inteira; o capítulo *Slices* mostrou as exceções. `bytes()` percorre os bytes. Para juntar textos, há três ferramentas:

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

A última parte existe por um motivo: **a ordem de um `HashMap` não é definida**. Percorrer o mesmo mapa duas vezes no mesmo programa dá a mesma ordem, mas outra execução pode dar outra. Para mostrar o resultado sempre igual, junte os pares num `Vec` e ordene. O `Vec<_>` deixa o compilador deduzir o tipo dos itens, `(&&str, &u32)`, e o `collect` junta o que o `iter` percorre; os dois voltam no capítulo *Closures e iteradores*.

## Como o HashMap acha a chave

A ideia é transformar a chave num lugar. Uma função, a de *hash*, mistura os bytes da chave e devolve um número, e o resto da divisão dele pelo tamanho da tabela diz onde guardar o par. Para procurar, o mapa refaz a conta e vai direto àquele lugar, sem olhar os outros. A figura usa uma conta de brinquedo no lugar do hash:

```figure hashmap-buckets
A conta sobre a chave diz em que lugar procurar.
```

Duas chaves diferentes podem cair no mesmo lugar, uma **colisão**. Por isso o mapa guarda a chave junto com o valor e, ao chegar no lugar, ainda compara com `==`. Vêm daí as duas exigências sobre o tipo da chave, as traits `Hash` e `Eq`. Um `f64` não tem nenhuma das duas, porque `NaN` não é igual nem a si mesmo. Declarar o mapa ainda passa; o erro vem na primeira chamada que precisa da chave:

```rust,compile_fail,E0599
use std::collections::HashMap;

let mut precos: HashMap<f64, i32> = HashMap::new();
precos.insert(1.5, 3);
```

O rustc diz que o `insert` existe, *but its trait bounds were not satisfied*, e lista o que faltou: `f64: Eq` e `f64: Hash`. É o E0599, o mesmo de um método que não existe, porque o `insert` só existe para quem tem as duas traits. Sem o tipo escrito na declaração, ou com `HashMap::from([(1.5, 3)])`, a mesma falta aparece como E0277, *the trait bound `{float}: Eq` is not satisfied*. O conserto é outra chave: o preço em centavos, num inteiro, serve.

Com poucas chaves por lugar, achar uma custa o mesmo num mapa de dez pares e num de um milhão: O(1) em média. No pior caso, com todas no mesmo lugar, a busca vira a de uma lista, O(n). Para isso não acontecer, o mapa cresce quando enche, e as chaves se espalham de novo, porque a divisão agora é por outro número. É por isso que a ordem de um mapa não quer dizer nada.

O hash do Rust, o SipHash 1-3, é mais lento que um feito só para ser rápido, e há um motivo. Ele mistura na conta números que mudam de um mapa para outro, e assim ninguém consegue mandar ao seu servidor uma lista de chaves que caiam todas no mesmo lugar. A tabela de verdade também é mais esperta que a da figura: é um porte da SwissTable, do Google, em que o par que colide vai para outro lugar livre, e não para uma lista.

## Qual coleção usar

| Coleção | Barato | Caro | Ordem |
|---|---|---|---|
| `Vec` | ler pelo índice e pôr ou tirar no fim, O(1) | pôr ou tirar no começo ou no meio, O(n) | a de chegada |
| `VecDeque` | pôr ou tirar nas duas pontas, O(1) | pôr ou tirar no meio, O(n) | a de chegada |
| `HashMap` | achar, pôr e tirar pela chave, O(1) em média | percorrer em ordem: só ordenando à parte | nenhuma |
| `BTreeMap` | achar, pôr e tirar pela chave, O(log n), e percorrer em ordem | um pouco mais lento que o `HashMap` em cada busca | a das chaves |

Na dúvida, comece com `Vec`. O erro comum com ele é tirar vários itens um a um: cada `remove(i)` empurra todos os seguintes uma casa, e num laço isso dá O(n²), um milhão de passos para mil itens. O `retain`, que recebe a condição para um item ficar, faz o mesmo em uma passada só.

## Resumo

- `Vec<T>`: lista que cresce. Índice para o que tem de existir, `get` para o que pode faltar.
- `for x in &v` lê, `for x in &mut v` altera com `*x`, `for x in v` consome.
- `String`: UTF-8 em bytes. `len` conta bytes, `chars` percorre caracteres, `format!` junta sem mover.
- `HashMap<K, V>`: valor pela chave, `get` devolve `Option`, `entry(...).or_insert(...)` para contar e acumular. A chave precisa de `Hash` e `Eq`, e a ordem não é definida.
