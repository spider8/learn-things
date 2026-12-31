## A mesma função para vários tipos

Duas funções que acham o maior item de uma lista, uma para números e outra para letras, têm o mesmo corpo:

```rust
fn largest_i32(list: &[i32]) -> &i32 {
    let mut largest = &list[0];
    for item in list {
        if item > largest {
            largest = item;
        }
    }
    largest
}

fn largest_char(list: &[char]) -> &char {
    let mut largest = &list[0];
    for item in list {
        if item > largest {
            largest = item;
        }
    }
    largest
}

fn main() {
    println!("{} {}", largest_i32(&[34, 50, 25]), largest_char(&['y', 'm', 'q']));
}
```

Um **genérico** escreve o corpo uma vez, com um tipo que fica em aberto. O nome do tipo vai entre `<` e `>` depois do nome da função, e por costume é uma letra maiúscula, `T`:

```rust,compile_fail,E0369
fn largest<T>(list: &[T]) -> &T {
    let mut largest = &list[0];
    for item in list {
        if item > largest {
            largest = item;
        }
    }
    largest
}

fn main() {
    println!("{}", largest(&[34, 50, 25]));
}
```

O compilador recusa, e com razão: `T` pode ser qualquer tipo, e nem todo tipo pode ser comparado com `>`. A função precisa dizer o que exige de `T`. A comparação vem de uma *trait* chamada `PartialOrd`, e o pedido se escreve `T: PartialOrd`:

```rust
fn largest<T: PartialOrd>(list: &[T]) -> &T {
    let mut largest = &list[0];
    for item in list {
        if item > largest {
            largest = item;
        }
    }
    largest
}

fn main() {
    println!("{} {} {}", largest(&[34, 50, 25]), largest(&['y', 'm', 'q']), largest(&["pera", "uva", "kiwi"]));
}
```

Agora a função serve para qualquer tipo comparável, e só para eles: chamá-la com uma lista de um tipo que não implementa `PartialOrd` é um erro de compilação no lugar da chamada.

Ela só não serve para uma lista vazia. O `list[0]` da primeira linha entra em pânico, e a assinatura não avisa quem chama. O jeito honesto é devolver um `Option<&T>`, com `None` para a lista vazia, que é o que o `iter().max()` da biblioteca padrão faz.

Genéricos não custam nada ao rodar. O compilador gera uma cópia da função para cada tipo usado, `largest` para `i32`, para `char` e para `&str`, como se você as tivesse escrito à mão. O preço aparece antes: compilar demora mais e o executável cresce. O nome disso é *monomorfização*:

```figure monomorphization
Uma função genérica vira uma cópia para cada tipo que o programa usa.
```

Structs e enums também podem ser genéricos, e você já usou vários: `Vec<T>`, `Option<T>`, `Result<T, E>`, `HashMap<K, V>`.

```rust
struct Pair<T> {
    a: T,
    b: T,
}

impl<T: PartialOrd> Pair<T> {
    fn largest(&self) -> &T {
        if self.a >= self.b { &self.a } else { &self.b }
    }
}

fn main() {
    let grades = Pair { a: 7.5, b: 9.0 };
    let names = Pair { a: "Bia", b: "Ana" };
    println!("{} {}", grades.largest(), names.largest());
}
```

O `impl<T: PartialOrd>` diz que esses métodos existem para todo `Pair<T>` em que `T` é comparável.

## Traits

Uma **trait** descreve um comportamento que vários tipos podem ter: um conjunto de métodos, com as assinaturas, que cada tipo implementa do seu jeito. É o que outras linguagens chamam de interface.

```rust,playground
trait Summary {
    fn summarize(&self) -> String;
}

struct Article {
    headline: String,
    paper: String,
}

struct Message {
    author: String,
    text: String,
}

impl Summary for Article {
    fn summarize(&self) -> String {
        format!("{}, no {}", self.headline, self.paper)
    }
}

impl Summary for Message {
    fn summarize(&self) -> String {
        format!("{}: {}", self.author, self.text)
    }
}

fn main() {
    let a = Article { headline: String::from("Chuva volta à cidade"), paper: String::from("Diário") };
    let m = Message { author: String::from("ana"), text: String::from("chego às 9") };
    println!("{}", a.summarize());
    println!("{}", m.summarize());
}
```

`impl Summary for Article` promete que `Article` tem todos os métodos da trait. Faltar um é erro:

```rust,compile_fail,E0046
trait Summary {
    fn summarize(&self) -> String;
    fn author(&self) -> String;
}

struct Message {
    author: String,
    text: String,
}

impl Summary for Message {
    fn summarize(&self) -> String {
        format!("{}: {}", self.author, self.text)
    }
}

fn main() {}
```

## Métodos com corpo padrão

Uma trait pode trazer o corpo de um método. Quem implementa a trait ganha esse método de graça e pode trocá-lo pelo seu. O corpo padrão pode chamar os outros métodos da trait, mesmo os que não têm corpo:

```rust
trait Summary {
    fn author(&self) -> String;

    fn summarize(&self) -> String {
        format!("(leia mais de {})", self.author())
    }
}

struct Message {
    author: String,
}

impl Summary for Message {
    fn author(&self) -> String {
        format!("@{}", self.author)
    }
}

fn main() {
    let m = Message { author: String::from("ana") };
    println!("{}", m.summarize());
}
```

## Traits como parâmetro

O ganho de uma trait aparece numa função que aceita qualquer tipo que a implemente. Há duas formas de escrever, que dizem a mesma coisa:

```rust
trait Summary {
    fn summarize(&self) -> String;
}

struct Message {
    author: String,
    text: String,
}

impl Summary for Message {
    fn summarize(&self) -> String {
        format!("{}: {}", self.author, self.text)
    }
}

fn notify(item: &impl Summary) {
    println!("Novo! {}", item.summarize());
}

fn notify_both<T: Summary>(a: &T, b: &T) {
    println!("{} / {}", a.summarize(), b.summarize());
}

fn main() {
    let m = Message { author: String::from("ana"), text: String::from("oi") };
    let r = Message { author: String::from("rui"), text: String::from("olá") };
    notify(&m);
    notify_both(&m, &r);
}
```

`&impl Summary` é a forma curta. A forma com `<T: Summary>` é útil quando dois parâmetros precisam ser do mesmo tipo, como em `notify_both`. Para exigir mais de uma trait, junte com `+`: `T: Summary + Clone`. Quando a lista fica longa, ela pode ir para depois da assinatura, num `where`:

```rust,ignore
fn compare<T, U>(a: &T, b: &U) -> bool
where
    T: Summary + PartialEq,
    U: Summary,
{
    // …
}
```

## Traits da biblioteca padrão

Boa parte do que você já usou é trait. O `{:?}` funciona com tipos que implementam `Debug`; o `==`, com os que implementam `PartialEq`; o `.clone()`, com `Clone`. O `#[derive(…)]` escreve essas implementações sozinho, para as traits que têm uma implementação óbvia: `Debug`, `Clone`, `Copy`, `PartialEq`, `Eq`, `PartialOrd`, `Ord`, `Hash` e `Default`.

O `{}` usa a trait `Display`, que não tem `derive`, porque não há um jeito óbvio de mostrar um tipo seu para uma pessoa:

```rust,compile_fail,E0277
struct Point {
    x: i32,
    y: i32,
}

fn main() {
    let p = Point { x: 1, y: -2 };
    println!("{p}");
}
```

Implementar `Display` é escrever um método, `fmt`, que recebe o destino do texto e escreve nele com `write!`:

```rust
use std::fmt;

struct Point {
    x: i32,
    y: i32,
}

impl fmt::Display for Point {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        write!(f, "({}, {})", self.x, self.y)
    }
}

fn main() {
    let p = Point { x: 1, y: -2 };
    println!("{p}");
    let text = p.to_string();
    println!("{} bytes", text.len());
}
```

Quem implementa `Display` ganha também o `to_string()`; o próximo capítulo mostra de onde ele vem.

## O ? converte erros com From

No capítulo *Erros com Result*, o `?` precisou de um `map_err` para virar o `ParseIntError` num erro do programa. A trait `From` ensina essa conversão uma vez, e o `?` a usa sozinho:

```rust
use std::num::ParseIntError;

enum AgeError {
    NotANumber(ParseIntError),
    Negative(i32),
}

impl From<ParseIntError> for AgeError {
    fn from(error: ParseIntError) -> Self {
        AgeError::NotANumber(error)
    }
}

fn parse_age(text: &str) -> Result<i32, AgeError> {
    let age = text.trim().parse::<i32>()?;
    if age < 0 {
        return Err(AgeError::Negative(age));
    }
    Ok(age)
}

fn main() {
    for text in ["31", "trinta", "-4"] {
        match parse_age(text) {
            Ok(age) => println!("{age} anos"),
            Err(AgeError::NotANumber(e)) => println!("{text:?}: {e}"),
            Err(AgeError::Negative(n)) => println!("{n} não é uma idade"),
        }
    }
}
```

O `?` passa o erro por `From::from` sempre, antes de devolver. Quando os dois tipos são iguais, a conversão devolve o próprio valor. Quando não são, ele precisa de uma implementação que leve de um ao outro, e sem ela o programa não compila:

```figure question-from
O `?` passa o erro por `From` antes de devolver.
```

## Resumo

- `fn f<T>(…)` escreve uma função para vários tipos; `T: Trait` diz o que ela exige deles.
- Uma trait é um conjunto de métodos; `impl Trait for Type` os implementa, e faltar um é erro.
- Métodos com corpo padrão vêm de graça e podem ser trocados.
- `&impl Trait` ou `<T: Trait>` aceitam qualquer tipo que implemente a trait; `+` e `where` juntam exigências.
- `derive` implementa as traits óbvias; `Display` se implementa à mão e dá o `to_string()`.
- `From` ensina o `?` a converter um erro em outro.
