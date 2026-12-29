## Por que Rust

Rust é uma linguagem de sistemas: compila para código de máquina, não tem coletor de lixo e dá controle sobre onde cada valor mora na memória, como C e C++. A diferença está no que o compilador confere. Antes de gerar o executável, ele prova que o programa não lê memória já liberada, não escreve em memória que outra parte do código está lendo e não compartilha dados entre threads de um jeito que dê corrida. Isso importa porque erros de memória são cerca de 70% das falhas graves de segurança do Chromium, um navegador escrito quase todo em C++, e metade deles é usar memória já liberada. Em Rust esse tipo de erro não compila, e um índice fora do limite, que só se descobre rodando, para o programa em vez de ler memória alheia. A exceção é o código marcado com `unsafe`, em que a responsabilidade passa a ser de quem escreve; ele fica para o último capítulo.

A versão 1.0 saiu em 2015, nascida na Mozilla. Hoje a linguagem é mantida por uma comunidade aberta e pela Rust Foundation, e aparece em lugares onde erro de memória custa caro: navegadores, o núcleo do Linux, o Android, serviços de nuvem e ferramentas de linha de comando que você talvez já use.

O preço é um compilador exigente. Ele recusa programas que outras linguagens aceitariam, e quem começa passa um bom tempo lendo mensagens de erro. Este curso foi feito em volta disso: cada exemplo roda aqui mesmo, cada exercício é corrigido pelo compilador e por testes, e as mensagens mais comuns vêm explicadas em português.

## Um programa

Todo programa em Rust começa pela função `main`. Aperte **Executar** no bloco abaixo: o `rustc` da sua máquina compila o exemplo e o roda.

```rust
fn main() {
    println!("Olá, Rust!");
}
```

Três detalhes já aparecem aqui. Funções são declaradas com `fn`. O corpo fica entre chaves. E `println!` termina com uma exclamação porque não é uma função, é uma **macro**: um pedaço de código que gera outro código durante a compilação. A exclamação é o jeito de reconhecer uma macro na leitura.

Cada instrução termina com ponto e vírgula. A indentação é de quatro espaços, por convenção; a ferramenta `rustfmt` formata o código assim, e quase todo projeto em Rust segue o que ela faz.

## Do texto ao executável

Rust é compilado antes de rodar. O compilador se chama `rustc` e transforma o arquivo-fonte num executável nativo, que roda sem precisar de Rust instalado:

```console
$ rustc main.rs
$ ./main
Olá, Rust!
```

O trabalho é feito em etapas, e cada uma só recebe o que a anterior aceitou. Primeiro ele lê o texto e confere a sintaxe; depois acha o que cada nome e cada macro quer dizer, confere os tipos e confere quem é dono de cada valor. Só então gera código de máquina, com a ajuda do LLVM, o mesmo gerador que o compilador `clang` usa para C, e um último programa, o *linker*, junta tudo num arquivo só.

```figure compile-pipeline
Cada erro aparece na etapa que o descobre. Conserte os três e veja até onde o programa vai.
```

Por isso é normal consertar um erro e ver aparecer outro que já estava lá.

No dia a dia quase ninguém chama o `rustc` direto. Quem faz isso é o **Cargo**, o gerenciador de projetos que vem junto: ele cria a estrutura de pastas, baixa as dependências (as *crates*), compila e roda os testes.

```console
$ cargo new ola
$ cd ola
$ cargo run
   Compiling ola v0.1.0
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.41s
     Running `target/debug/ola`
Hello, world!
```

O `cargo new` gera um `Cargo.toml`, que descreve o projeto, e um `src/main.rs` com um `main` pronto. O `cargo run` compila em modo de depuração e roda.

São dois modos. O de depuração compila rápido, não otimiza e confere se as contas com inteiros estouram; o executável vai para `target/debug`. O de lançamento, com `cargo run --release`, demora mais para compilar, otimiza, não confere estouros e grava em `target/release`: é nele que se mede desempenho. Há ainda o `cargo check`, que para antes de gerar código de máquina. Como essa é a etapa mais demorada, é ele que se usa enquanto se escreve, só para ver os erros.

O `Cargo.toml` também diz a **edição** do projeto. Edições são versões da linguagem que podem mudar detalhes de sintaxe sem quebrar o código antigo: cada crate escolhe a sua, e crates de edições diferentes funcionam juntas. A mais recente é a 2024, e é com ela que o app compila tudo.

> Os exemplos dos capítulos e os exercícios não usam o Cargo: cada um é um arquivo só, compilado direto pelo `rustc` com `--edition 2024`. Para projetos seus, fora do curso, use sempre o Cargo.

## Macros de formatação

O `println!` imprime uma linha. O primeiro argumento é um texto fixo com marcadores entre chaves, e cada `{}` é trocado por um valor:

```rust
let linguagem = "Rust";
let ano = 2015;
println!("{} chegou à versão 1.0 em {}.", linguagem, ano);
println!("{linguagem} chegou à versão 1.0 em {ano}.");
```

As duas linhas imprimem a mesma coisa. Na segunda, o nome da variável vai dentro das chaves, o que costuma ser mais fácil de ler. Depois de dois pontos, dentro das chaves, vem o formato:

```rust
let pi = 3.14159265;
let nome = "Ana";
println!("pi com duas casas: {pi:.2}");
println!("[{nome:>6}] alinhado à direita em 6 colunas");
println!("[{nome:<6}] alinhado à esquerda");
println!("[{pi:*>8.2}] com asteriscos no espaço que sobra");
println!("{:?}", (1, "dois", 3.0));
```

As peças do formato têm ordem fixa, e todas são opcionais: o caractere que preenche, o alinhamento (`<`, `^` no centro ou `>`), a largura, um ponto com o número de casas e o tipo. Assim, `{pi:*>8.2}` se lê "preencha com `*`, à direita, em 8 colunas, com 2 casas", e dá `****3.14`.

O tipo muda o jeito de escrever o valor: `x` mostra um inteiro em hexadecimal e `b`, em binário. O `?` usa a formatação de depuração, que funciona com tuplas, listas e muitos outros tipos que o `{}` não sabe mostrar. Ela vai aparecer bastante.

A macro `format!` aceita os mesmos marcadores, mas em vez de imprimir ela devolve o texto montado, como um `String`. É o que você usa quando o texto é o resultado de uma função:

```rust
let nome = "Bia";
let saudacao = format!("Olá, {nome}!");
println!("{saudacao} ({} bytes)", saudacao.len());
```

O `len` conta os **bytes** do texto, não as letras: o `á` de `Olá` ocupa dois. O capítulo de slices volta a esse assunto.

Existem também `print!`, que não pula linha no fim, e `eprintln!`, que escreve na saída de erro.

## O compilador como professor

O bloco abaixo tem um erro de digitação. Aperte **Compilar** e leia a resposta inteira antes de continuar.

```rust,compile_fail
fn main() {
    prinltn!("Olá!");
}
```

A mensagem tem sempre a mesma anatomia:

```figure error-anatomy
Toque em cada parte da mensagem.
```

Muitos erros vêm com um código, como `E0382`. O comando `rustc --explain E0382` mostra uma explicação longa, com exemplos; no app, essa explicação abre num clique no próprio cartão do erro, e os erros mais comuns têm também um resumo em português.

Um conselho que vale para o curso inteiro: quando aparecerem vários erros, comece pelo primeiro. Os seguintes muitas vezes são consequência dele e somem juntos.

Avisos são diferentes de erros. O programa compila e roda, mas o compilador desconfia de alguma coisa, como uma variável que nunca é lida:

```rust,aviso
let resposta = 42;
let sem_uso = 0;
println!("{resposta}");
```

O aviso `` unused variable: `sem_uso` `` não impede nada, mas quase sempre aponta um engano de verdade, e vale deixar os avisos em zero. Quando a variável não usada é intencional, o próprio aviso ensina a calar: comece o nome com `_`.

## Comentários

Duas barras começam um comentário que vai até o fim da linha. Comentários de bloco ficam entre `/*` e `*/`. Três barras, `///`, escrevem documentação: o `cargo doc` transforma esses comentários em páginas de referência.

```rust
/// Devolve o dobro de `n`.
fn dobro(n: i32) -> i32 {
    n * 2 // a última expressão é o valor devolvido; o capítulo 3 explica
}

fn main() {
    /* um comentário
       em várias linhas */
    println!("{}", dobro(21));
}
```

## Como são os exercícios

Cada exercício é um arquivo `.rs`. Os de **Faça compilar** começam com um erro de propósito: leia a mensagem, conserte, e os testes rodam. Os de **Implemente** compilam, mas as funções ainda não fazem o que deviam; escreva o corpo delas até os testes passarem. Os de **Refatore** já funcionam: reescreva o código do jeito que o enunciado pede, sem mudar o resultado. Nos de **Preveja**, você lê um programa e diz o que ele faz antes de compilá-lo.

Os testes são funções marcadas com `#[test]` que chamam o seu código e conferem o resultado com `assert_eq!(obtido, esperado)`. Quando um teste falha, o painel mostra os dois valores lado a lado. O que o seu código imprimir com `println!` durante um teste também aparece lá, o que ajuda a investigar.
