## Juntar dados que andam juntos

Uma tupla junta valores de tipos diferentes, mas os campos dela não têm nome: `(String, u32, bool)` não diz se o número é a idade ou o ano de cadastro. Uma **struct** é a mesma ideia com nomes. Primeiro se declara o formato, uma vez, fora das funções:

```rust
struct User {
    name: String,
    email: String,
    logins: u32,
    active: bool,
}

fn main() {
    let ana = User {
        name: String::from("Ana"),
        email: String::from("ana@exemplo.com"),
        logins: 1,
        active: true,
    };
    println!("{} <{}>: {} acessos, ativa: {}", ana.name, ana.email, ana.logins, ana.active);
}
```

Para criar um valor, a *instância*, todos os campos precisam receber valor, em qualquer ordem. Esquecer um é erro:

```rust,compile_fail,E0063
struct Point {
    x: i32,
    y: i32,
}

fn main() {
    let p = Point { x: 3 };
    println!("{}", p.x);
}
```

O E0063 diz *missing field `y` in initializer of `Point`*. É a mesma regra das variáveis: em Rust nada nasce sem valor.

## Mutabilidade é da instância inteira

Não dá para marcar só um campo como mutável. Se a variável é `mut`, todos os campos podem mudar; se não é, nenhum:

```rust
struct Counter {
    name: String,
    value: u32,
}

fn main() {
    let mut clicks = Counter { name: String::from("cliques"), value: 0 };
    clicks.value += 1;
    clicks.value += 1;
    println!("{}: {}", clicks.name, clicks.value);
}
```

## Atalhos na criação

Quando uma variável tem o mesmo nome do campo, basta o nome. É comum numa função que monta a struct a partir dos parâmetros:

```rust
struct User {
    name: String,
    email: String,
    logins: u32,
}

fn new_user(name: String, email: String) -> User {
    User { name, email, logins: 0 }
}

fn main() {
    let u = new_user(String::from("Bia"), String::from("bia@exemplo.com"));
    println!("{} {} {}", u.name, u.email, u.logins);
}
```

E para criar uma instância parecida com outra, `..other` no fim preenche os campos que faltam com os da outra:

```rust,compile_fail,E0382
struct User {
    name: String,
    email: String,
    logins: u32,
}

fn main() {
    let ana = User { name: String::from("Ana"), email: String::from("ana@x.com"), logins: 3 };
    let copy = User { email: String::from("ana@y.com"), ..ana };
    println!("{} {}", copy.name, copy.logins);
    println!("{}", ana.name);
}
```

Cuidado: `..ana` funciona como uma atribuição campo a campo. `logins` é `u32`, que é `Copy`, e é copiado. `name` é `String`, e é **movido** para `copy`. Depois disso, `ana.name` não vale mais, e o último `println!` dá E0382.

`ana.email` e `ana.logins` continuam valendo, porque o email não veio de `ana` e o número foi copiado. A `ana` inteira é que não: passá-la a uma função também dá E0382, com a mensagem *use of partially moved value*, até que o campo que falta receba outro valor.

## Structs de tupla

Às vezes os nomes dos campos não acrescentam nada, mas um nome para o tipo ajuda. Uma struct de tupla tem campos numerados, como uma tupla, e um nome próprio:

```rust,compile_fail,E0308
struct Meters(f64);
struct Feet(f64);

fn area(side: Meters) -> f64 {
    side.0 * side.0
}

fn main() {
    let height = Feet(10.0);
    println!("{}", area(height));
}
```

`Meters` e `Feet` guardam o mesmo `f64`, mas são tipos diferentes, e passar um pelo outro é E0308. Um tipo assim, que embrulha outro só para ganhar um nome, se chama *newtype*. É um jeito barato de fazer o compilador recusar a mistura de unidades, que com dois `f64` soltos passaria em silêncio.

## Imprimir uma struct

O `{}` do `println!` não sabe mostrar uma struct sua, porque não há um jeito único e óbvio de fazer isso. O `{:?}` mostra o formato de depuração, mas só para tipos que pedem por ele:

```rust,compile_fail,E0277
struct Point {
    x: i32,
    y: i32,
}

fn main() {
    let p = Point { x: 1, y: 2 };
    println!("{p:?}");
}
```

O E0277 diz que `Point` *doesn't implement `Debug`*, e o `help` traz o conserto: a linha `#[derive(Debug)]` antes da struct. Ela pede ao compilador que escreva sozinho o código que imprime todos os campos.

```rust
#[derive(Debug)]
struct Point {
    x: i32,
    y: i32,
}

fn main() {
    let p = Point { x: 1, y: 2 };
    println!("{p:?}");
    println!("{p:#?}");   // um campo por linha
#     let _ = p.x + p.y;
}
```

O `derive` funciona para outras capacidades também. As que mais aparecem: `Clone` (permite `.clone()`), `PartialEq` (permite comparar com `==`, e por isso `assert_eq!`) e `Copy` (requer que todos os campos sejam `Copy`). O capítulo *Genéricos e traits* explica o que está por trás.

## Mover ou copiar uma struct

Uma struct sua é movida na atribuição, como um `String`, mesmo que todos os campos dela sejam `Copy`. Esta tem um único campo `u8` e é movida em `let b = a`. O `.0` lê o primeiro campo:

```rust,compile_fail,E0382
struct Age(u8);

fn main() {
    let a = Age(25);
    let b = a;
    println!("{} {}", a.0, b.0);
}
```

Como o campo é `Copy`, o `derive` pode implementar `Clone` e `Copy` para a struct. Agora os dois nomes continuam válidos:

```rust,playground
#[derive(Clone, Copy)]
struct Age(u8);

fn main() {
    let a = Age(25);
    let b = a;
    println!("{} {}", a.0, b.0);
}
```

## Métodos

Funções que trabalham com uma struct podem morar junto dela, num bloco `impl`. Elas viram **métodos**, chamados com ponto:

```rust
struct Rectangle {
    width: u32,
    height: u32,
}

impl Rectangle {
    fn area(&self) -> u32 {
        self.width * self.height
    }

    fn double(&mut self) {
        self.width *= 2;
        self.height *= 2;
    }

    fn square(side: u32) -> Self {
        Self { width: side, height: side }
    }
}

fn main() {
    let mut screen = Rectangle { width: 16, height: 9 };
    println!("área: {}", screen.area());
    screen.double();
    println!("depois de dobrar: {}", screen.area());
    let tile = Rectangle::square(20);
    println!("azulejo: {}", tile.area());
}
```

O primeiro parâmetro de um método diz o que ele faz com a instância, com as mesmas regras de posse dos capítulos anteriores:

- `&self` só lê. É o caso mais comum.
- `&mut self` altera, e por isso `screen` precisa ser `let mut`.
- `self` toma a posse, e a instância deixa de valer depois da chamada. Serve para métodos que transformam o valor em outra coisa.

`screen.area()` é só um jeito mais curto de escrever `Rectangle::area(&screen)`: o compilador põe o `&` ou o `&mut` que o método pede.

Uma função dentro do `impl` sem `self`, como `square`, é uma **função associada**. Ela é chamada com `::` e o nome do tipo, e costuma servir para criar instâncias. O nome `new` é a convenção para o construtor principal: `Rectangle::new(16, 9)`. `Self` dentro do `impl` é um apelido para o tipo do bloco.

## Onde moram os campos

Uma struct guarda os campos dentro dela, num pedaço só de memória; aqui, na pilha. Um campo `String` traz para dentro dela o ponteiro, o `len` e o `cap`, e os caracteres ficam no heap, como sempre. Uma struct é dona dos seus campos: quando ela é descartada, o texto do nome é devolvido junto.

O tamanho da struct nem sempre é a soma dos campos. Este `User` é o do começo do capítulo sem o `email`, para a conta ficar curta:

```rust
use std::mem::size_of;

struct User {
    name: String,
    logins: u32,
    active: bool,
}

fn main() {
    let sum = size_of::<String>() + size_of::<u32>() + size_of::<bool>();
    println!("campos: {sum} bytes, struct: {} bytes", size_of::<User>());
#   let u = User { name: String::new(), logins: 0, active: true };
#   let _ = (u.name, u.logins, u.active);
}
```

Numa máquina de 64 bits sai 29 e 32. Os três bytes de diferença são **enchimento**, e estão no fim da struct. Cada tipo tem um *alinhamento*, o número de que o endereço dele tem de ser múltiplo: 8 para o `String`, 4 para o `u32`, e para a struct o maior entre os campos, aqui 8. O tamanho de um tipo é sempre múltiplo do alinhamento, para que numa lista o item seguinte também comece num lugar permitido:

```figure struct-bytes
Os 32 bytes de um `User`, e para que servem os três do fim.
```

O enchimento também pode aparecer entre os campos, e aí a ordem deles pesa. O compilador os troca de lugar para desperdiçar menos, então a ordem em que você escreve não é uma promessa sobre a memória. Em C ela é, e quem passa uma struct para uma biblioteca em C pede essa regra com `#[repr(C)]`:

```figure field-order
Mude a ordem dos campos e veja o enchimento.
```
