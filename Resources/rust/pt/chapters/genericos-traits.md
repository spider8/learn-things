## A mesma função para vários tipos

Duas funções que acham o maior item de uma lista, uma para números e outra para letras, têm o mesmo corpo:

```rust
fn maior_numero(lista: &[i32]) -> &i32 {
    let mut maior = &lista[0];
    for item in lista {
        if item > maior {
            maior = item;
        }
    }
    maior
}

fn maior_letra(lista: &[char]) -> &char {
    let mut maior = &lista[0];
    for item in lista {
        if item > maior {
            maior = item;
        }
    }
    maior
}

fn main() {
    println!("{} {}", maior_numero(&[34, 50, 25]), maior_letra(&['y', 'm', 'q']));
}
```

Um **genérico** escreve o corpo uma vez, com um tipo que fica em aberto. O nome do tipo vai entre `<` e `>` depois do nome da função, e por costume é uma letra maiúscula, `T`:

```rust,compile_fail,E0369
fn maior<T>(lista: &[T]) -> &T {
    let mut maior = &lista[0];
    for item in lista {
        if item > maior {
            maior = item;
        }
    }
    maior
}

fn main() {
    println!("{}", maior(&[34, 50, 25]));
}
```

O compilador recusa, e com razão: `T` pode ser qualquer tipo, e nem todo tipo pode ser comparado com `>`. A função precisa dizer o que exige de `T`. A comparação vem de uma *trait* chamada `PartialOrd`, e o pedido se escreve `T: PartialOrd`:

```rust
fn maior<T: PartialOrd>(lista: &[T]) -> &T {
    let mut maior = &lista[0];
    for item in lista {
        if item > maior {
            maior = item;
        }
    }
    maior
}

fn main() {
    println!("{} {} {}", maior(&[34, 50, 25]), maior(&['y', 'm', 'q']), maior(&["pera", "uva", "kiwi"]));
}
```

Agora a função serve para qualquer tipo comparável, e só para eles: chamá-la com uma lista de um tipo que não implementa `PartialOrd` é um erro de compilação no lugar da chamada.

Ela só não serve para uma lista vazia. O `lista[0]` da primeira linha entra em pânico, e a assinatura não avisa quem chama. O jeito honesto é devolver um `Option<&T>`, com `None` para a lista vazia, que é o que o `iter().max()` da biblioteca padrão faz.

Genéricos não custam nada ao rodar. O compilador gera uma cópia da função para cada tipo usado, `maior` para `i32`, para `char` e para `&str`, como se você as tivesse escrito à mão. O preço aparece antes: compilar demora mais e o executável cresce. O nome disso é *monomorfização*:

```figure monomorphization
Uma função genérica vira uma cópia para cada tipo que o programa usa.
```

Structs e enums também podem ser genéricos, e você já usou vários: `Vec<T>`, `Option<T>`, `Result<T, E>`, `HashMap<K, V>`.

```rust
struct Par<T> {
    a: T,
    b: T,
}

impl<T: PartialOrd> Par<T> {
    fn maior(&self) -> &T {
        if self.a >= self.b { &self.a } else { &self.b }
    }
}

fn main() {
    let notas = Par { a: 7.5, b: 9.0 };
    let nomes = Par { a: "Bia", b: "Ana" };
    println!("{} {}", notas.maior(), nomes.maior());
}
```

O `impl<T: PartialOrd>` diz que esses métodos existem para todo `Par<T>` em que `T` é comparável.

## Traits

Uma **trait** descreve um comportamento que vários tipos podem ter: um conjunto de métodos, com as assinaturas, que cada tipo implementa do seu jeito. É o que outras linguagens chamam de interface.

```rust,playground
trait Resumo {
    fn resumo(&self) -> String;
}

struct Noticia {
    titulo: String,
    jornal: String,
}

struct Mensagem {
    autor: String,
    texto: String,
}

impl Resumo for Noticia {
    fn resumo(&self) -> String {
        format!("{}, no {}", self.titulo, self.jornal)
    }
}

impl Resumo for Mensagem {
    fn resumo(&self) -> String {
        format!("{}: {}", self.autor, self.texto)
    }
}

fn main() {
    let n = Noticia { titulo: String::from("Chuva volta à cidade"), jornal: String::from("Diário") };
    let m = Mensagem { autor: String::from("ana"), texto: String::from("chego às 9") };
    println!("{}", n.resumo());
    println!("{}", m.resumo());
}
```

`impl Resumo for Noticia` promete que `Noticia` tem todos os métodos da trait. Faltar um é erro:

```rust,compile_fail,E0046
trait Resumo {
    fn resumo(&self) -> String;
    fn autor(&self) -> String;
}

struct Mensagem {
    autor: String,
    texto: String,
}

impl Resumo for Mensagem {
    fn resumo(&self) -> String {
        format!("{}: {}", self.autor, self.texto)
    }
}

fn main() {}
```

## Métodos com corpo padrão

Uma trait pode trazer o corpo de um método. Quem implementa a trait ganha esse método de graça e pode trocá-lo pelo seu. O corpo padrão pode chamar os outros métodos da trait, mesmo os que não têm corpo:

```rust
trait Resumo {
    fn autor(&self) -> String;

    fn resumo(&self) -> String {
        format!("(leia mais de {})", self.autor())
    }
}

struct Mensagem {
    autor: String,
}

impl Resumo for Mensagem {
    fn autor(&self) -> String {
        format!("@{}", self.autor)
    }
}

fn main() {
    let m = Mensagem { autor: String::from("ana") };
    println!("{}", m.resumo());
}
```

## Traits como parâmetro

O ganho de uma trait aparece numa função que aceita qualquer tipo que a implemente. Há duas formas de escrever, que dizem a mesma coisa:

```rust
trait Resumo {
    fn resumo(&self) -> String;
}

struct Mensagem {
    autor: String,
    texto: String,
}

impl Resumo for Mensagem {
    fn resumo(&self) -> String {
        format!("{}: {}", self.autor, self.texto)
    }
}

fn anunciar(item: &impl Resumo) {
    println!("Novo! {}", item.resumo());
}

fn anunciar_dois<T: Resumo>(a: &T, b: &T) {
    println!("{} / {}", a.resumo(), b.resumo());
}

fn main() {
    let m = Mensagem { autor: String::from("ana"), texto: String::from("oi") };
    let r = Mensagem { autor: String::from("rui"), texto: String::from("olá") };
    anunciar(&m);
    anunciar_dois(&m, &r);
}
```

`&impl Resumo` é a forma curta. A forma com `<T: Resumo>` é útil quando dois parâmetros precisam ser do mesmo tipo, como em `anunciar_dois`. Para exigir mais de uma trait, junte com `+`: `T: Resumo + Clone`. Quando a lista fica longa, ela pode ir para depois da assinatura, num `where`:

```rust,ignore
fn comparar<T, U>(a: &T, b: &U) -> bool
where
    T: Resumo + PartialEq,
    U: Resumo,
{
    // …
}
```

## Traits da biblioteca padrão

Boa parte do que você já usou é trait. O `{:?}` funciona com tipos que implementam `Debug`; o `==`, com os que implementam `PartialEq`; o `.clone()`, com `Clone`. O `#[derive(…)]` escreve essas implementações sozinho, para as traits que têm uma implementação óbvia: `Debug`, `Clone`, `Copy`, `PartialEq`, `Eq`, `PartialOrd`, `Ord`, `Hash` e `Default`.

O `{}` usa a trait `Display`, que não tem `derive`, porque não há um jeito óbvio de mostrar um tipo seu para uma pessoa:

```rust,compile_fail,E0277
struct Ponto {
    x: i32,
    y: i32,
}

fn main() {
    let p = Ponto { x: 1, y: -2 };
    println!("{p}");
}
```

Implementar `Display` é escrever um método, `fmt`, que recebe o destino do texto e escreve nele com `write!`:

```rust
use std::fmt;

struct Ponto {
    x: i32,
    y: i32,
}

impl fmt::Display for Ponto {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        write!(f, "({}, {})", self.x, self.y)
    }
}

fn main() {
    let p = Ponto { x: 1, y: -2 };
    println!("{p}");
    let texto = p.to_string();
    println!("{} bytes", texto.len());
}
```

Quem implementa `Display` ganha também o `to_string()`; o próximo capítulo mostra de onde ele vem.

## O ? converte erros com From

No capítulo *Erros com Result*, o `?` precisou de um `map_err` para virar o `ParseIntError` num erro do programa. A trait `From` ensina essa conversão uma vez, e o `?` a usa sozinho:

```rust
use std::num::ParseIntError;

enum ErroDeIdade {
    NaoNumero(ParseIntError),
    Negativa(i32),
}

impl From<ParseIntError> for ErroDeIdade {
    fn from(erro: ParseIntError) -> Self {
        ErroDeIdade::NaoNumero(erro)
    }
}

fn ler_idade(texto: &str) -> Result<i32, ErroDeIdade> {
    let idade = texto.trim().parse::<i32>()?;
    if idade < 0 {
        return Err(ErroDeIdade::Negativa(idade));
    }
    Ok(idade)
}

fn main() {
    for texto in ["31", "trinta", "-4"] {
        match ler_idade(texto) {
            Ok(idade) => println!("{idade} anos"),
            Err(ErroDeIdade::NaoNumero(e)) => println!("{texto:?}: {e}"),
            Err(ErroDeIdade::Negativa(n)) => println!("{n} não é uma idade"),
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
- Uma trait é um conjunto de métodos; `impl Trait for Tipo` os implementa, e faltar um é erro.
- Métodos com corpo padrão vêm de graça e podem ser trocados.
- `&impl Trait` ou `<T: Trait>` aceitam qualquer tipo que implemente a trait; `+` e `where` juntam exigências.
- `derive` implementa as traits óbvias; `Display` se implementa à mão e dá o `to_string()`.
- `From` ensina o `?` a converter um erro em outro.
