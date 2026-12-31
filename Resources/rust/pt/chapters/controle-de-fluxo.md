## Decidir com if

O `if` testa uma condição e escolhe um caminho. Nada de novo até aqui, a não ser a falta de parênteses em volta da condição:

```rust
let temperature = 31;
if temperature > 30 {
    println!("calor");
} else if temperature < 15 {
    println!("frio");
} else {
    println!("agradável");
}
```

A diferença para muitas linguagens está no que pode ir na condição: só um `bool`. Em C, JavaScript ou Python, um número diferente de zero ou um texto não vazio contam como verdadeiro. Em Rust, não existe essa conversão:

```rust,compile_fail,E0308
let items = 3;
if items {
    println!("o carrinho tem itens");
}
```

O erro é o E0308, *expected `bool`, found integer*. O conserto é dizer o que você quer saber: `if items > 0`. Parece burocracia, mas some uma classe inteira de enganos, como testar um contador quando a intenção era testar outra coisa.

## if devolve valor

No capítulo anterior você viu que um bloco termina numa expressão e vale o que ela vale. O `if` é uma expressão também: cada braço é um bloco, e o `if` inteiro vale o braço que rodou. Por isso ele pode ficar do lado direito de um `let`:

```rust
let orders = 12;
let shipping = if orders >= 10 { 0 } else { 15 };
println!("frete: R$ {shipping}");
```

Não há operador ternário (`condition ? a : b`) em Rust porque não precisa: o `if` já faz esse papel. Para isso funcionar, os dois braços precisam ter o mesmo tipo, já que `shipping` só pode ter um:

```rust,compile_fail,E0308
let orders = 12;
let shipping = if orders >= 10 { 0 } else { "a calcular" };
println!("{shipping}");
```

E0308 de novo, agora com a mensagem *`if` and `else` have incompatible types*. O compilador aponta os dois braços e diz o tipo de cada um.

Um `if` sem `else`, usado como valor, também não serve: quando a condição é falsa, não haveria valor nenhum.

## loop

O `loop` repete um bloco para sempre, até um `break`. O `continue` pula para a próxima volta:

```rust
let mut n = 0;
loop {
    n += 1;
    if n % 2 == 0 {
        continue;   // pula os pares
    }
    if n > 7 {
        break;
    }
    println!("{n}");
}
```

O `loop` também é uma expressão. O valor que vai junto com o `break` é o valor do `loop` inteiro, o que serve para repetir uma tentativa até ela dar certo e guardar o resultado:

```rust
let mut attempt = 1;
let square = loop {
    if attempt * attempt > 50 {
        break attempt * attempt;
    }
    attempt += 1;
};
println!("primeiro quadrado acima de 50: {square}");
```

Com laços um dentro do outro, `break` e `continue` valem para o mais interno. Para sair do de fora, dê um nome a ele, um rótulo que começa com aspa simples:

```rust
'rows: for row in 1..=3 {
    for column in 1..=3 {
        if row * column == 4 {
            println!("achei o 4 em {row},{column}");
            break 'rows;
        }
    }
}
```

```figure labelled-break
`break` sai do laço de dentro; com o rótulo, sai dos dois.
```

## while

O `while` repete enquanto a condição for verdadeira. É o laço certo quando você não sabe quantas voltas vai dar, só quando parar:

```rust
let mut balance = 100;
let mut months = 0;
while balance > 0 {
    balance -= 30;
    months += 1;
}
println!("{months} meses");
```

Cuidado com o tipo: se `balance` fosse `u32`, a quarta subtração tentaria chegar a −20, e um `u32` não tem negativos. Em modo de depuração isso é um `panic!`, como no capítulo anterior. Com `i32`, a conta passa por −20 sem problema e o laço termina.

A condição também pode ser "enquanto houver um item para tirar da lista". Isso se escreve `while let`, e fica para o capítulo *Enums e match*, junto com o `if let`.

## for

Para percorrer uma sequência, use `for`. Ele funciona com intervalos e com arrays:

```rust
for i in 1..4 {
    print!("{i} ");      // 1 2 3: o fim fica de fora
}
println!();
for i in 1..=4 {
    print!("{i} ");      // 1 2 3 4: com =, o fim entra
}
println!();
for i in (1..=3).rev() {
    print!("{i} ");      // 3 2 1
}
println!();

let grades = [7, 9, 4];
for grade in grades {
    print!("{grade} ");
}
println!();
```

Um intervalo só anda para a frente. Com o começo maior que o fim, como em `for i in 5..=1`, ele é vazio e o corpo não roda nenhuma vez, sem erro. Para descer, use `.rev()`, como no terceiro laço; para andar de quatro em quatro, `.step_by(4)`.

```figure range-stepper
Escolha um intervalo e veja que números o corpo recebe.
```

Dá para percorrer um array com um `while` e um índice, mas o `for` é melhor por dois motivos. Primeiro, não há índice para errar: com `while i <= grades.len()` em vez de `<`, a última volta lê fora do array e o programa entra em pânico. Segundo, o `for` não precisa conferir o limite a cada acesso, porque ele mesmo produz só posições válidas.

```rust,should_panic
let grades = [7, 9, 4];
let mut i = 0;
while i <= grades.len() {     // <= em vez de <
    println!("{}", grades[i]);
    i += 1;
}
```

Quando você precisa do índice também, peça os dois: `for (i, grade) in grades.iter().enumerate()`. Esse `.iter()` e o que mais dá para fazer com ele são assunto do capítulo *Closures e iteradores*.

## Qual laço usar

- `for` para percorrer um intervalo ou uma coleção. É o mais comum.
- `while` quando a parada depende de uma condição que muda dentro do laço.
- `loop` quando a saída fica no meio do bloco, ou quando o laço precisa devolver um valor.

Nos três, a condição de parada é sua responsabilidade. Um laço que nunca termina compila sem aviso; nos exercícios, cada teste tem 3 segundos para acabar, e um laço sem fim aparece como teste interrompido.
