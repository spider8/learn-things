## Macros declarativas (`macro_rules!`)

Enquanto funções recebem valores com tipos fixos, uma **macro** transforma código antes da verificação de tipos. Isso permite aceitar número variável de argumentos (como `vec![]` e `println!`) ou gerar implementações repetitivas.

```rust,playground
macro_rules! mapa {
    ( $( $chave:expr => $valor:expr ),* $(,)? ) => {{
        let mut m = std::collections::HashMap::new();
        $( m.insert($chave, $valor); )*
        m
    }};
}

fn main() {
    let notas = mapa! {
        "Ana" => 9,
        "Bia" => 10,
    };
    println!("Ana={}, total={}", notas["Ana"], notas.len());
}
```

À esquerda do `=>` está um **padrão**, e à direita o **código** que entra no lugar da chamada. `$( … ),*` quer dizer "isto, repetido, com vírgula no meio". Mude o número de pares e veja o que a macro escreve:

```figure macro-expansion
A macro casa a chamada com o padrão e copia o corpo uma vez para cada repetição.
```

A última opção da figura mostra por que uma macro do Rust não é uma colagem de texto. `dobro!(1 + 2)` captura `1 + 2` como uma **expressão** inteira e a multiplica por 2, o que dá 6. Numa macro de C, que cola texto, sairia `1 + 2 * 2`, que dá 5.

Cada fragmento tem um especificador: `$x:expr` (expressão), `$n:ident` (identificador), `$t:ty` (tipo) ou `$tok:tt` (árvore de tokens). Macros declarativas são **higiênicas**: uma variável criada dentro da macro (como `m` acima) não colide com uma variável de mesmo nome no código de quem chamou. A higiene vale para variáveis locais; uma função ou um tipo declarado pela macro fica visível com o nome que ela escreveu.

## Quando a macro não faz o que você queria

Uma macro pode ter várias regras, separadas por `;`. O compilador as tenta de cima para baixo e fica com a primeira que casa, então a mais específica vem antes. É assim que se escreve uma macro que chama a si mesma: uma regra para o caso que acaba, outra para o que continua.

```rust
macro_rules! soma {
    ($unico:expr) => { $unico };
    ($primeiro:expr, $($resto:expr),+) => { $primeiro + soma!($($resto),+) };
}

fn main() {
    println!("{}", soma!(1, 2, 3)); // vira 1 + (2 + 3)
}
```

Sem a primeira regra, a chamada `soma!(3)` do fim não casaria com nada, e o erro seria *unexpected end of macro invocation*.

Há um limite nessa busca. Quando um `$x:expr` começa a ler, ele vai até o fim da expressão ou dá erro na hora: o compilador não volta atrás para tentar a regra de baixo. Se uma regra começa com uma palavra fixa, como `(vazio)`, ponha-a antes da que começa com `$x:expr`.

Para ver o código gerado, use `cargo expand`, uma ferramenta instalada à parte. Ela imprime o seu programa com todas as macros já trocadas, e quase sempre o engano fica evidente. E se a macro vai ser usada em outro crate, escreva os nomes do seu crate com `$crate::` na frente, como `$crate::Mapa`: sem isso eles seriam procurados no crate de quem chama.

## Derive e as macros procedurais

Para gerar código complexo a partir de structs e enums (como `#[derive(Serialize)]`), existem também as **macros procedurais**, escritas em um crate separado com `proc-macro = true` no `Cargo.toml`.

> Prefira funções, genéricos e traits sempre que eles resolverem o problema. Recorra a macros quando precisar de aridade variável ou sintaxe que funções não expressam.
