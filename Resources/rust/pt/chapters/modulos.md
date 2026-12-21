## Organizar e esconder

Um programa pequeno cabe num arquivo e num punhado de funções. Quando cresce, duas coisas começam a fazer falta: agrupar o que trata do mesmo assunto, e esconder os detalhes que o resto do programa não deveria tocar. Os **módulos** fazem as duas.

Um módulo é um espaço de nomes. Ele é aberto com `mod`, e o que está dentro é acessado com `::`, como `String::from` ou `std::collections::HashMap`:

```rust
mod cozinha {
    pub fn preparar(prato: &str) -> String {
        format!("{} temperado e pronto", lavar(prato))
    }

    fn lavar(ingrediente: &str) -> String {
        format!("{ingrediente} lavado")
    }
}

fn main() {
    println!("{}", cozinha::preparar("arroz"));
}
```

## Tudo começa privado

Repare no `pub` antes de `preparar`. Em Rust, tudo o que é declarado num módulo é **privado**: só o próprio módulo e os que estão dentro dele enxergam. O `pub` torna o item público. `lavar` ficou sem `pub` e é um detalhe da cozinha; o `main` não consegue chamá-la:

```rust,compile_fail,E0603
mod cozinha {
    pub fn preparar(prato: &str) -> String {
        format!("{} temperado e pronto", lavar(prato))
    }

    fn lavar(ingrediente: &str) -> String {
        format!("{ingrediente} lavado")
    }
}

fn main() {
    println!("{}", cozinha::lavar("feijão"));
}
```

Começar privado é de propósito. O que é público vira uma promessa: outras partes do programa passam a depender daquilo, e mudar quebra todas elas. O que é privado pode ser reescrito à vontade, porque ninguém de fora o usa.

## Caminhos

Um módulo pode ter outros dentro. O caminho até um item parte de um destes lugares:

- `crate::`, a raiz do programa (o arquivo principal);
- `self::`, o módulo atual;
- `super::`, o módulo de cima;
- ou o nome de um módulo visível dali, como em `cozinha::preparar`.

```rust,playground
mod restaurante {
    pub fn abrir() -> String {
        format!("{} e {}", salao::arrumar(), self::salao::mesas())
    }

    fn nome() -> &'static str {
        "Casa da Ana"
    }

    pub mod salao {
        pub fn arrumar() -> String {
            format!("salão do {} arrumado", super::nome())
        }

        pub fn mesas() -> u32 {
            12
        }
    }
}

fn main() {
    println!("{}", restaurante::abrir());
    println!("{} mesas", crate::restaurante::salao::mesas());
}
```

`salao` vê `nome` mesmo sendo privada, porque está dentro de `restaurante`: privado quer dizer "deste módulo e dos de dentro". Para que o `main` chegue a `mesas`, os dois passos do caminho precisam ser públicos, o `pub mod salao` e o `pub fn mesas`.

O `&'static str` é o tipo de um texto entre aspas; o capítulo de lifetimes explica o `'static`.

## use

Escrever o caminho inteiro toda vez cansa. O `use` traz um nome para o escopo atual:

```rust
use std::collections::HashMap;
use std::fmt::Write as _;

mod medidas {
    pub mod comprimento {
        pub fn cm_para_polegadas(cm: f64) -> f64 {
            cm / 2.54
        }
    }
}

use medidas::comprimento;

fn main() {
    let mut tamanhos = HashMap::new();
    tamanhos.insert("tela", comprimento::cm_para_polegadas(33.0));

    let mut texto = String::new();
    write!(texto, "{:.1} polegadas", tamanhos["tela"]).unwrap();
    println!("{texto}");
}
```

Para funções, o costume é trazer o módulo, como no exemplo: `comprimento::cm_para_polegadas(…)` deixa claro de onde a função vem. Um `use` da própria função também compila. Para tipos, como `HashMap`, traz-se o próprio tipo. `as` dá outro nome ao que foi trazido; `as _` traz uma trait só para usar os métodos dela, sem ocupar um nome (o `write!` num `String` precisa da trait `Write`, e traits são o próximo capítulo). Vários itens do mesmo lugar cabem num `use` só: `use std::collections::{HashMap, HashSet};`.

## Structs com campos privados

O `pub` de uma struct torna público o tipo, mas cada campo continua privado até ganhar o seu. É assim que um tipo garante uma regra: se ninguém de fora mexe no campo, só os métodos do módulo decidem o que ele vale.

```rust,compile_fail,E0616
mod banco {
    pub struct Conta {
        pub titular: String,
        saldo: i64,
    }

    impl Conta {
        pub fn abrir(titular: &str) -> Conta {
            Conta { titular: titular.to_string(), saldo: 0 }
        }

        pub fn depositar(&mut self, valor: i64) {
            if valor > 0 {
                self.saldo += valor;
            }
        }

        pub fn saldo(&self) -> i64 {
            self.saldo
        }
    }
}

fn main() {
    let mut conta = banco::Conta::abrir("Ana");
    conta.depositar(500);
    println!("{}: {}", conta.titular, conta.saldo);
}
```

O `saldo` só muda por `depositar`, que recusa valores negativos, e então nenhuma conta fica negativa por um depósito. Para ler, há o método `saldo()`: troque `conta.saldo` por `conta.saldo()` e o programa compila. Pelo mesmo motivo, fora do módulo não dá para criar uma `Conta` escrevendo os campos: falta acesso ao `saldo`, e o caminho é a função `abrir`.

Num enum é o contrário: um `pub enum` tem todas as variantes públicas, porque um enum com variantes escondidas não poderia ser usado num `match`.

## Módulos em arquivos

Num projeto de verdade, cada módulo costuma ficar no seu arquivo. A declaração `mod cozinha;`, com ponto e vírgula em vez de chaves, diz ao compilador para buscar o conteúdo em `cozinha.rs`, ao lado do arquivo que a declarou, ou em `cozinha/mod.rs`:

```rust,ignore
// src/main.rs
mod cozinha;

fn main() {
    println!("{}", cozinha::preparar("arroz"));
}

// src/cozinha.rs
pub fn preparar(prato: &str) -> String {
    format!("{prato} pronto")
}
```

Projetos assim são criados e compilados pelo **Cargo**, a ferramenta que vem com o Rust: `cargo new nome` cria a pasta com `Cargo.toml` e `src/main.rs`, e `cargo run` compila e roda. No `Cargo.toml` ficam as dependências, que são outras *crates* (bibliotecas) baixadas do [crates.io](https://crates.io). Os exercícios deste app são um arquivo só, compilado direto pelo rustc, então os módulos aqui são todos escritos com chaves.

## Resumo

- `mod nome { … }` agrupa itens; `nome::item` os alcança.
- Tudo começa privado: visível no próprio módulo e nos de dentro. `pub` abre.
- Caminhos partem de `crate::`, `self::`, `super::` ou de um nome visível.
- `use` traz um nome para o escopo; `as` o renomeia.
- Campos de struct são privados mesmo numa `pub struct`, o que deixa os métodos garantirem as regras do tipo. Variantes de um `pub enum` são todas públicas.
