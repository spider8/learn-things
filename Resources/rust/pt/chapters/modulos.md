## Organizar e esconder

Um programa pequeno cabe num arquivo e num punhado de funções. Quando cresce, duas coisas começam a fazer falta: agrupar o que trata do mesmo assunto, e esconder os detalhes que o resto do programa não deveria tocar. Os **módulos** fazem as duas.

Um módulo é um espaço de nomes. Ele é aberto com `mod`, e o que está dentro é acessado com `::`, como `String::from` ou `std::collections::HashMap`:

```rust
mod kitchen {
    pub fn prepare(dish: &str) -> String {
        format!("{} temperado e pronto", wash(dish))
    }

    fn wash(ingredient: &str) -> String {
        format!("{ingredient} lavado")
    }
}

fn main() {
    println!("{}", kitchen::prepare("arroz"));
}
```

## Tudo começa privado

Repare no `pub` antes de `prepare`. Em Rust, tudo o que é declarado num módulo é **privado**: só o próprio módulo e os que estão dentro dele enxergam. O `pub` torna o item público. `wash` ficou sem `pub` e é um detalhe da cozinha; o `main` não consegue chamá-la:

```rust,compile_fail,E0603
mod kitchen {
    pub fn prepare(dish: &str) -> String {
        format!("{} temperado e pronto", wash(dish))
    }

    fn wash(ingredient: &str) -> String {
        format!("{ingredient} lavado")
    }
}

fn main() {
    println!("{}", kitchen::wash("feijão"));
}
```

Entre os dois extremos há o `pub(crate)`: visível no programa inteiro e em mais lugar nenhum. Num programa sozinho ele quase não muda nada, mas numa biblioteca é a diferença entre o que as suas outras partes usam e o que você promete a quem a instalar.

Começar privado é de propósito. O que é público vira uma promessa: outras partes do programa passam a depender daquilo, e mudar quebra todas elas. O que é privado pode ser reescrito à vontade, porque ninguém de fora o usa.

## Caminhos

Um módulo pode ter outros dentro. O caminho até um item parte de um destes lugares:

- `crate::`, a raiz do programa (o arquivo principal);
- `self::`, o módulo atual;
- `super::`, o módulo de cima;
- ou o nome de um módulo visível dali, como em `kitchen::prepare`.

```rust,playground
mod restaurant {
    pub fn open() -> String {
        format!("{}, {}", kitchen::light(), self::dining_room::set_up())
    }

    fn name() -> &'static str {
        "Casa da Ana"
    }

    mod kitchen {
        pub fn light() -> String {
            String::from("fogão aceso")
        }
    }

    pub mod dining_room {
        pub fn set_up() -> String {
            format!("salão da {} arrumado", super::name())
        }

        pub fn tables() -> u32 {
            12
        }
    }
}

fn main() {
    println!("{}", restaurant::open());
    println!("{} mesas", crate::restaurant::dining_room::tables());
}
```

`dining_room` vê `name` mesmo sendo privada, porque está dentro de `restaurant`: privado quer dizer "deste módulo e dos de dentro". Para que o `main` chegue a `tables`, os dois passos do caminho precisam ser públicos, o `pub mod dining_room` e o `pub fn tables`. `light` também tem `pub`, mas está atrás de `kitchen`, que não tem.

```figure module-tree
Escolha de onde você olha: o que dá para ver, e com que caminho.
```

O `&'static str` é o tipo de um texto entre aspas; o capítulo *Lifetimes* explica o `'static`.

## use

Escrever o caminho inteiro toda vez cansa. O `use` traz um nome para o escopo atual:

```rust
use std::collections::HashMap;
use std::fmt::Write as _;

mod measures {
    pub mod length {
        pub fn cm_to_inches(cm: f64) -> f64 {
            cm / 2.54
        }
    }
}

use measures::length;

fn main() {
    let mut sizes = HashMap::new();
    sizes.insert("tela", length::cm_to_inches(33.0));

    let mut text = String::new();
    write!(text, "{:.1} polegadas", sizes["tela"]).unwrap();
    println!("{text}");
}
```

Para funções, o costume é trazer o módulo, como no exemplo: `length::cm_to_inches(…)` deixa claro de onde a função vem. Um `use` da própria função também compila. Para tipos, como `HashMap`, traz-se o próprio tipo. `as` dá outro nome ao que foi trazido; `as _` traz uma trait só para usar os métodos dela, sem ocupar um nome (o `write!` num `String` precisa da trait `Write`, e traits são o próximo capítulo). Vários itens do mesmo lugar cabem num `use` só: `use std::collections::{HashMap, HashSet};`.

Um `use` também é privado: o nome curto só vale no módulo em que ele foi escrito. Com `pub use`, o nome passa a valer para quem está de fora, como se o item tivesse nascido ali. É assim que uma biblioteca organiza o código em muitos módulos e mostra a quem a usa um caminho curto:

```rust
mod store {
    mod stock {
        pub fn total() -> u32 {
            42
        }
    }

    pub use stock::total;   // de fora, é loja::total
}

fn main() {
    println!("{}", store::total());
}
```

## Structs com campos privados

O `pub` de uma struct torna público o tipo, mas cada campo continua privado até ganhar o seu. É assim que um tipo garante uma regra: se ninguém de fora mexe no campo, só os métodos do módulo decidem o que ele vale.

```rust,compile_fail,E0616
mod bank {
    pub struct Account {
        pub holder: String,
        balance: i64,
    }

    impl Account {
        pub fn open(holder: &str) -> Account {
            Account { holder: holder.to_string(), balance: 0 }
        }

        pub fn deposit(&mut self, amount: i64) {
            if amount > 0 {
                self.balance += amount;
            }
        }

        pub fn balance(&self) -> i64 {
            self.balance
        }
    }
}

fn main() {
    let mut account = bank::Account::open("Ana");
    account.deposit(500);
    println!("{}: {}", account.holder, account.balance);
}
```

O `balance` só muda por `deposit`, que recusa valores negativos, e então nenhuma conta fica negativa por um depósito. Para ler, há o método `balance()`: troque `account.balance` por `account.balance()` e o programa compila. Pelo mesmo motivo, fora do módulo não dá para criar uma `Account` escrevendo os campos: falta acesso ao `balance`, e o caminho é a função `open`.

Num enum é o contrário: um `pub enum` tem todas as variantes públicas, porque um enum com variantes escondidas não poderia ser usado num `match`.

## Módulos em arquivos

Num projeto de verdade, cada módulo costuma ficar no seu arquivo. A declaração `mod kitchen;`, com ponto e vírgula em vez de chaves, diz ao compilador para buscar o conteúdo em `kitchen.rs`, ao lado do arquivo que a declarou, ou em `kitchen/mod.rs`:

```rust,ignore
// src/main.rs
mod kitchen;

fn main() {
    println!("{}", kitchen::prepare("arroz"));
}

// src/cozinha.rs
mod oven;

pub fn prepare(dish: &str) -> String {
    oven::bake(dish)
}

// src/cozinha/forno.rs
pub fn bake(dish: &str) -> String {
    format!("{dish} assado")
}
```

As pastas seguem a árvore dos módulos. Os que `kitchen` declara ficam numa pasta com o nome dela:

```pastas
restaurant/
  Cargo.toml
  src/
    main.rs        mod kitchen;
    kitchen.rs     mod oven;
    kitchen/
      oven.rs     pub fn bake
```

Aqui mora o engano mais comum de quem começa: tratar `mod` como um `import`. O `mod kitchen;` **põe** o arquivo na árvore, e isso acontece uma vez só, no módulo de cima. Quem precisa dele em outro lugar escreve `use crate::kitchen;` ou o caminho inteiro.

Escrever `mod kitchen;` de novo em outro arquivo procura um segundo arquivo, no lugar que corresponde àquele, e em geral dá E0583, *file not found for module*.

O engano contrário é mais silencioso. Um arquivo que nenhum `mod` declara não faz parte do programa: o compilador nem o abre, e um erro dentro dele não aparece. Se você criou o arquivo e a função "não existe", falta o `mod`.

Projetos assim são criados e compilados pelo **Cargo**, a ferramenta que vem com o Rust: `cargo new name` cria a pasta com `Cargo.toml` e `src/main.rs`, e `cargo run` compila e roda. No `Cargo.toml` ficam as dependências, bibliotecas baixadas do [crates.io](https://crates.io). Três palavras se confundem aqui. Um *módulo* é um pedaço da árvore. Um *crate* é uma árvore inteira, que o compilador lê de uma vez e transforma num programa ou numa biblioteca. Um *pacote* é o que um `Cargo.toml` descreve, com um crate ou mais. Os exercícios deste app são um arquivo só, compilado direto pelo rustc, então os módulos aqui são todos escritos com chaves.

## Resumo

- `mod name { … }` agrupa itens; `name::item` os alcança.
- Tudo começa privado: visível no próprio módulo e nos de dentro. `pub` abre.
- Caminhos partem de `crate::`, `self::`, `super::` ou de um nome visível.
- `use` traz um nome para o escopo; `as` o renomeia.
- Campos de struct são privados mesmo numa `pub struct`, o que deixa os métodos garantirem as regras do tipo. Variantes de um `pub enum` são todas públicas.
