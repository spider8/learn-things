## Nomes para valores

O `let` dá um nome a um valor. O compilador deduz o tipo pelo valor e pelo uso, então na maior parte do tempo não é preciso escrevê-lo. Quando é preciso, ou quando você quer deixar claro, o tipo vem depois de dois pontos:

```rust
let ano = 2024;          // i32: o tipo padrão dos inteiros
let preco: f64 = 9.90;   // anotação explícita
let ativo = true;        // bool
println!("{ano} {preco} {ativo}");
```

Esse "dar nome" tem um termo técnico que aparece nas mensagens do compilador: *binding*, a ligação entre um nome e um valor. O livro oficial e o compilador falam muito em *bind* e *binding*; quando aparecerem, pense em "o nome que o `let` criou".

Uma variável precisa receber valor antes de ser lida. Rust não tem valor padrão implícito, nem `null`: ler uma variável que pode não ter sido inicializada é erro de compilação.

```rust,compile_fail,E0381
let total: i32;
println!("{total}");
```

## Imutável por padrão

Toda variável nasce imutável. Depois que o `let` liga o nome ao valor, o valor não muda:

```rust,compile_fail,E0384
let tentativas = 0;
tentativas = tentativas + 1;
println!("{tentativas}");
```

O erro é o E0384, *cannot assign twice to immutable variable*. Repare no `help` da mensagem: o compilador sugere exatamente o conserto, `let mut`.

A escolha tem motivo. Quando um valor não pode mudar, quem lê o código sabe que o que viu na declaração vale até o fim, sem procurar atribuições espalhadas pela função. E o compilador também usa isso: boa parte das garantias de Rust sobre memória e threads depende de saber quem pode alterar o quê.

## let mut

Para um valor que muda, peça com `mut`:

```rust
let mut tentativas = 0;
tentativas += 1;
tentativas += 1;
println!("{tentativas} tentativas");
```

O `mut` é uma marca para o leitor: aqui algo vai mudar. Use quando precisar, e só quando precisar. Se você declarar `mut` e nunca alterar o valor, o compilador avisa (`variable does not need to be mutable`).

## Sombreamento

Um novo `let` com um nome que já existe cria uma variável **nova**, que esconde a anterior. Isso se chama sombreamento (*shadowing*):

```rust,playground
let x = 5;
let x = x + 1;      // um x novo, calculado a partir do antigo
{
    let x = x * 2;  // dentro do bloco, outro x
    println!("dentro do bloco: {x}");
}
println!("fora do bloco: {x}");
```

Dentro das chaves, o `x` vale 12; quando o bloco termina, o `x` de dentro deixa de existir e o de fora, que vale 6, volta a ser o visível. O primeiro `x`, o que vale 5, também continua na memória até o fim: ele perdeu o nome, não o lugar. Com um número isso não custa nada, mas com um texto grande é memória ocupada, e o capítulo de ownership mostra quando ela é devolvida.

Sombrear é diferente de mudar. Com `let`, cada versão do nome continua imutável, e a nova pode até ter **outro tipo**. Isso é útil quando um mesmo dado passa por etapas, como um texto que vira número:

```rust
let idade = "  32 ";
let idade = idade.trim();                  // ainda texto: "32"
let idade: u32 = idade.parse().unwrap();   // agora um número
println!("daqui a um ano: {}", idade + 1);
```

Com `mut` isso não funciona, porque uma variável mutável muda de valor, mas nunca de tipo:

```rust,compile_fail,E0308
let mut espacos = "   ";
espacos = espacos.len();
println!("{espacos}");
```

O erro é o E0308, *mismatched types*: o compilador esperava um `&str`, que é o tipo do texto, e recebeu um `usize`, o tipo de um tamanho. A figura mostra de onde vem a diferença:

```figure shadow-vs-mut
Um novo `let` cria outro lugar; `mut` escreve no mesmo.
```

> O `.unwrap()` do exemplo acima diz "se a conversão falhar, pare o programa". O `parse` pode falhar com um texto como `"trinta"`, e o capítulo sobre tratamento de erros mostra as alternativas. Por enquanto, `unwrap` serve.

## Constantes

Uma constante é declarada com `const`, sempre com o tipo escrito, e o nome vai em maiúsculas com sublinhados:

```rust
const SEGUNDOS_POR_HORA: u32 = 60 * 60;
const LIMITE_DE_TENTATIVAS: u8 = 3;

fn main() {
    println!("{SEGUNDOS_POR_HORA} segundos, {LIMITE_DE_TENTATIVAS} tentativas");
}
```

Três coisas separam uma constante de uma variável imutável. A constante nunca aceita `mut`. O valor dela precisa ser calculável durante a compilação, então pode ser uma conta como `60 * 60`, mas não o resultado de ler um arquivo. E ela pode ser declarada fora de qualquer função, valendo para o arquivo inteiro. Use constantes para os números com significado no seu programa, em vez de espalhar `3600` pelo código.

Uma `const` não ocupa um lugar fixo na memória: o compilador copia o valor para cada ponto em que ela é usada. Existe também `static`, que se declara do mesmo jeito e é o contrário disso: um lugar só, com um endereço que vale do começo ao fim do programa. É o que se usa quando todas as partes do programa precisam olhar para o mesmo dado, e não para cópias iguais.

## Escopo

Uma variável existe do `let` até o fim do bloco em que foi declarada. Fora dele, o nome simplesmente não existe:

```rust,compile_fail,E0425
fn main() {
    {
        let mensagem = "só aqui dentro";
        println!("{mensagem}");
    }
    println!("{mensagem}");
}
```

O erro E0425, *cannot find value*, é o mesmo de um nome digitado errado: para o compilador, fora do bloco, `mensagem` nunca foi declarada. Essa ideia de escopo vai crescer de importância: no capítulo sobre posse, o fim do escopo é o momento em que a memória de um valor é devolvida.

## Resumo

- `let` liga um nome a um valor; o tipo costuma ser deduzido.
- Variáveis são imutáveis até você pedir `mut`.
- Um novo `let` com o mesmo nome sombreia o anterior, e pode mudar o tipo.
- `const` é para valores fixos, conhecidos na compilação, com tipo explícito.
- Um nome vale até o fim do bloco onde foi declarado.
