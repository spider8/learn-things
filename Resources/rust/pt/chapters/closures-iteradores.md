## Funções escritas no lugar

Uma **closure** é uma função sem nome, escrita onde vai ser usada. Os parâmetros ficam entre barras, e o corpo vem depois:

```rust
fn main() {
    let double = |x: i32| x * 2;
    let add = |a: i32, b: i32| -> i32 {
        let total = a + b;
        total
    };
    println!("{} {}", double(21), add(2, 3));
}
```

Os tipos podem ficar de fora: o compilador os deduz do primeiro uso. Ela já apareceu em `map`, `find` e `map_err`, onde quem chama passa um pedaço de comportamento para quem é chamado.

A diferença para uma função comum é que uma closure **enxerga as variáveis de onde foi escrita**, e pode usá-las no corpo:

```rust
fn main() {
    let limit = 10;
    let above = |x: i32| x > limit;
    println!("{} {}", above(3), above(15));
}
```

Uma `fn` dentro do `main` não poderia ler `limit`. A closure *captura* a variável.

## Como uma closure captura

Ela captura do jeito mais leve que o corpo permite, com as mesmas regras de empréstimo de sempre:

- se só lê, pega uma referência `&`;
- se altera, pega uma `&mut`, e a própria closure precisa ser `let mut`, porque chamá-la altera algo;
- se consome o valor (move para outro lugar), toma a posse.

```rust
fn main() {
    let mut clicks = 0;
    let mut click = || clicks += 1;
    click();
    click();
    println!("{clicks} cliques");
}
```

Enquanto `click` existir e ainda for usada, ela segura a `&mut` de `clicks`. Ler `clicks` no meio disso é o E0502 do capítulo *Referências e empréstimos*:

```rust,compile_fail,E0502
fn main() {
    let mut clicks = 0;
    let mut click = || clicks += 1;
    println!("{clicks} cliques");
    click();
}
```

A palavra `move` antes das barras faz a closure tomar a posse de tudo o que usa, mesmo que só leia. É o que se usa quando a closure vai viver mais que a função que a criou, como no capítulo *Threads e comunicação*. Um valor `Copy` é copiado para dentro: com `move`, um `clicks += 1` mudaria a cópia da closure, e o `clicks` de fora continuaria em 0.

A captura é por campo. Usar `config.name` dentro da closure empresta só esse campo, e o resto de `config` continua livre.

## A closure é uma struct

Onde ficam essas capturas? O compilador escreve, para cada closure do seu código, uma **struct** com um campo para cada coisa capturada, e o corpo vira um método dela. Troque o corpo e veja o que entra na struct:

```figure closure-capture
O corpo decide o que cabe dentro da closure e como ela pode ser chamada.
```

Duas perguntas que se confundem ficam separadas aí. O `move` decide **como** a variável entra, emprestada ou inteira. O que o corpo **faz** com ela decide quantas vezes a closure pode ser chamada, que é o assunto da próxima seção.

Como cada closure é uma struct própria, cada uma tem um tipo que só o compilador sabe escrever, mesmo que duas tenham o mesmo texto. Para devolver uma, diga o que ela faz em vez do tipo: `impl Fn(i32) -> i32`.

```rust
fn adder(k: i32) -> impl Fn(i32) -> i32 {
    move |x| x + k
}

fn main() {
    let plus_ten = adder(10);
    println!("{} {}", plus_ten(1), size_of_val(&plus_ten));
}
```

Ela ocupa 4 bytes, os do `k` que levou consigo. Sem o `move`, o campo seria um `&k`, e `k` morre quando `adder` termina: é o erro E0373.

## Closures como parâmetro

Para receber uma closure, a função diz que tipo de chamada ela aceita, com uma destas três traits:

- `Fn`: pode ser chamada várias vezes e não altera o que capturou;
- `FnMut`: pode ser chamada várias vezes e altera o que capturou;
- `FnOnce`: pode ser chamada ao menos uma vez, mesmo que consuma o que capturou.

Cada uma aceita também as anteriores: quem pede `FnOnce` recebe qualquer closure, e quem pede `Fn` só recebe as que não alteram nem consomem nada. Ao escrever uma função, peça o mínimo de que ela precisa: se chama a closure uma vez só, `FnOnce`.

```rust,playground
fn apply_twice(f: impl Fn(i32) -> i32, x: i32) -> i32 {
    f(f(x))
}

fn main() {
    let add_ten = |n| n + 10;
    println!("{}", apply_twice(add_ten, 1));
    println!("{}", apply_twice(|n| n * n, 3));
}
```

A biblioteca padrão usa isso em todo lugar. `sort_by_key` ordena por uma chave que você calcula:

```rust
fn main() {
    let mut names = vec!["Valentina", "Bia", "Rui", "Ana Clara"];
    names.sort_by_key(|name| name.len());
    println!("{names:?}");
}
```

## Iteradores

Um **iterador** entrega uma sequência de itens, um de cada vez. Por trás de todo `for` existe um. Ele é qualquer tipo que implemente a trait `Iterator`, que tem um método obrigatório:

```rust,ignore
trait Iterator {
    type Item;
    fn next(&mut self) -> Option<Self::Item>;
}
```

Cada `next` devolve `Some(item)` até a sequência acabar, e então `None`. O `type Item` é o tipo dos itens, que cada iterador define:

```rust
fn main() {
    let grades = vec![7, 9];
    let mut it = grades.iter();
    println!("{:?}", it.next());
    println!("{:?}", it.next());
    println!("{:?}", it.next());
}
```

O `for` é isso escrito de um jeito curto. Quando você escreve `for x in v { … }`, o compilador entende:

```rust
fn main() {
    let v = vec![7, 9];
    let mut it = v.into_iter();
    while let Some(x) = it.next() {
        println!("{x}");
    }
}
```

O `into_iter` recebe `v` por valor. É por isso que `for x in v` consome o vetor e `for x in &v` não: neste, quem é consumida é a referência.

Um `Vec` dá três iteradores, que correspondem aos três jeitos do `for` do capítulo *Vec, String e HashMap*: `iter()` entrega `&T`, `iter_mut()` entrega `&mut T`, e `into_iter()` consome o `Vec` e entrega cada `T`.

## Adaptadores e consumidores

Os métodos de `Iterator` se dividem em dois grupos. Os **adaptadores** transformam um iterador em outro: `map` muda cada item, `filter` deixa passar só alguns, `enumerate` junta a posição, `rev` inverte, `take(n)` para depois de `n`, `skip(n)` pula `n`, `zip` anda junto com outro iterador. Os **consumidores** pedem os itens e dão um resultado. `sum`, `count`, `max`, `min` e `collect` (que junta os itens numa coleção) vão até o fim; `find`, `any` e `all` param assim que sabem a resposta.

```rust
fn main() {
    let prices = vec![12.0, 45.5, 8.25, 30.0];

    let total: f64 = prices.iter().sum();
    let expensive = prices.iter().filter(|p| **p > 20.0).count();
    let discounted: Vec<f64> = prices.iter().map(|p| p * 0.9).collect();
    let has_cheap = prices.iter().any(|p| *p < 10.0);

    println!("{total} {expensive} {discounted:?} {has_cheap}");
}
```

O `**p` e o `*p` aparecem porque `iter()` entrega referências, e `filter` empresta cada item mais uma vez. Quando a conta incomoda, `.copied()` logo depois do `iter()` transforma cada `&f64` em `f64`.

O `collect` precisa saber em que coleção juntar, e é por isso que `discounted` tem o tipo escrito. Ele também sabe juntar texto: `.collect::<String>()` cola uma sequência de letras ou de textos.

E sabe juntar `Result`. Se cada item pode falhar, peça um `Result` com a lista dentro, e o `collect` para no primeiro erro:

```rust
fn main() {
    let good: Result<Vec<i32>, _> = ["7", "9"].iter().map(|s| s.parse::<i32>()).collect();
    let bad: Result<Vec<i32>, _> = ["7", "x", "9"].iter().map(|s| s.parse::<i32>()).collect();
    println!("{good:?} {bad:?}");
}
```

O tipo escrito à esquerda é que escolhe. Com `Vec<Result<i32, _>>` sairia uma lista com os acertos e os erros misturados. Com `Result<Vec<i32>, _>`, um `?` no fim já deixa você com a lista limpa ou devolve o erro.

## Iteradores são preguiçosos

Um adaptador sozinho não faz nada. `map` só monta o iterador; a closure roda quando alguém pede os itens, um por vez. Um iterador montado e não consumido é quase sempre um engano, e o compilador avisa:

```rust,aviso
fn main() {
    let v = vec![1, 2, 3];
    v.iter().map(|x| x * 2);
}
```

Por isso os encadeamentos terminam num consumidor. E por isso dá para encadear vários adaptadores sem criar listas intermediárias: cada item passa pelo encadeamento inteiro antes do próximo começar.

```rust
fn main() {
    let v = vec![1, 2, 3, 4, 5, 6];
    let r: Vec<i32> = v.iter().filter(|x| **x % 2 == 0).map(|x| x * 10).take(2).collect();
    println!("{r:?}");
}
```

Leia o encadeamento de trás para a frente: quem manda é o último. Acompanhe os pedidos subindo e os itens descendo, e compare com um laço para cada etapa:

```figure iterator-pull
O `collect` pede e os itens vêm um a um; quem não é pedido nunca é visitado.
```

A diferença cresce com a lista. Com um milhão de números, o encadeamento pararia no mesmo quarto item.

Com textos é a mesma coisa. Este junta as iniciais das palavras de mais de duas letras, sem montar nenhuma lista no caminho:

```rust
fn main() {
    let text = "a chuva molhou o jardim de maria";
    let initials: String = text
        .split_whitespace()
        .filter(|w| w.len() > 2)
        .map(|w| w.chars().next().unwrap().to_ascii_uppercase())
        .collect();
    println!("{initials}");
}
```

## Um iterador seu

Qualquer tipo com um `next` vira iterador, e ganha todos os adaptadores e consumidores de graça:

```rust
struct Counter {
    current: u32,
    end: u32,
}

impl Iterator for Counter {
    type Item = u32;

    fn next(&mut self) -> Option<u32> {
        if self.current >= self.end {
            return None;
        }
        self.current += 1;
        Some(self.current)
    }
}

fn main() {
    let sum: u32 = Counter { current: 0, end: 5 }.filter(|n| n % 2 == 1).sum();
    println!("{sum}");
}
```

## Laço ou iterador?

Compilados com otimização, os dois costumam dar código equivalente: o compilador desmonta o encadeamento e gera um laço como o que você escreveria. E, como não há índice, não há índice para conferir a cada volta, o que um laço com `v[i]` pode ter de fazer. A escolha é de leitura. Um encadeamento curto, que diz o que se quer (*os preços acima de 20, contados*), costuma ser mais claro que um `for` com variáveis de apoio. Um laço com vários casos especiais pode ser mais claro como laço.

## Resumo

- `|x| x + 1` é uma closure; ela enxerga e captura as variáveis de onde foi escrita, por `&`, `&mut` ou posse (`move`).
- Uma closure é uma struct com o que capturou, e cada uma tem um tipo próprio. Para devolver uma, use `impl Fn(…)`.
- `Fn`, `FnMut` e `FnOnce` dizem como uma closure pode ser chamada; `impl Fn(i32) -> i32` recebe uma.
- Um iterador tem `next`, que devolve `Option`. `iter`, `iter_mut` e `into_iter` dão `&T`, `&mut T` e `T`.
- Adaptadores (`map`, `filter`, `enumerate`, `zip`…) montam; consumidores (`sum`, `count`, `collect`, `any`…) pedem os itens.
- Nada roda até um consumidor pedir. `collect` precisa do tipo da coleção.
