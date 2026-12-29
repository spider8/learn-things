## Inteiros com tamanho

Rust tem um tipo inteiro para cada tamanho, com e sem sinal. O nome diz tudo: `i` para inteiros com sinal, `u` para sem sinal (*unsigned*), e o número de bits.

- `i8`, `i16`, `i32`, `i64`, `i128`: com sinal. Um `i8` vai de −128 a 127.
- `u8`, `u16`, `u32`, `u64`, `u128`: só positivos e zero. Um `u8` vai de 0 a 255.
- `isize` e `usize`: do tamanho de um endereço de memória da máquina, 64 bits num Mac atual. O `usize` é o tipo de índices e tamanhos: o `len()` de um texto ou de uma lista devolve `usize`.

Sem outra pista, um inteiro é `i32`. Os literais aceitam sublinhados para separar milhares e um sufixo com o tipo:

```rust
let populacao = 215_300_000u64;
let byte = 0xFFu8;          // hexadecimal: 255
let mascara = 0b1010_1010;  // binário: 170, um i32
println!("{populacao} {byte} {mascara}");
println!("u8 vai de {} a {}", u8::MIN, u8::MAX);
```

Num `u8`, os oito bits valem 128, 64, 32, 16, 8, 4, 2 e 1, e o número é a soma dos que estão ligados. Um `i8` tem os mesmos oito bits, com uma diferença só: o da esquerda vale −128. Daí o intervalo de −128 a 127, e daí o −1 ser `11111111`, que é −128 mais 127. Esse jeito de guardar negativos se chama *complemento de dois*, e todos os tipos `i` o usam.

Os números com vírgula são `f64` (o padrão) e `f32`. Eles guardam a parte decimal como uma soma de metades: 1/2, 1/4, 1/8 e assim por diante. Alguns números simples em base 10 não cabem numa soma dessas, e `0.1` é um deles. O que fica guardado é o valor mais próximo, e o erro aparece numa conta:

```rust
let soma = 0.1 + 0.2;
println!("{soma}");                             // 0.30000000000000004
println!("{}", soma == 0.3);                    // false
println!("{}", (soma - 0.3_f64).abs() < 1e-9);  // true
```

Por isso não se comparam decimais com `==`, e sim com uma tolerância, como na última linha. E dinheiro se guarda em centavos, num inteiro: R$ 0,10 é o número 10, exato.

O `bool` é `true` ou `false`. E o `char` guarda um **valor escalar Unicode**, entre aspas simples, ocupando 4 bytes. Uma letra acentuada como `é` e a maioria dos emojis cabem num `char`; alguns desenhos que parecem um só, como as bandeiras, são sequências de vários:

```rust
let media = 7.5;            // f64
let letra = 'ç';
let caranguejo = '🦀';
println!("{media} {letra} {caranguejo}");
```

## Quando a conta não cabe

Somar 1 a um `u8` que vale 255 não tem resposta que caiba em 8 bits. O que acontece depende do modo de compilação. Em modo de depuração, o modo do `cargo run` e do app, o programa para com um `panic!`:

```rust,should_panic
fn somar(a: u8, b: u8) -> u8 {
    a + b
}

fn main() {
    println!("{}", somar(200, 50));
    println!("{}", somar(200, 100));
}
```

A primeira chamada imprime 250; a segunda para com *attempt to add with overflow*. Em modo de lançamento (`--release`), a mesma conta não confere nada e dá a volta: 300 − 256 = 44. Nenhum dos dois é o que você quer num programa que pode receber números grandes, então os inteiros oferecem métodos que dizem o que fazer:

```rust,playground
let a: u8 = 200;
println!("{:?}", a.checked_add(100));    // None: não coube
println!("{:?}", a.checked_add(50));     // Some(250)
println!("{}", a.saturating_add(100));   // 255: para no limite
println!("{}", a.wrapping_add(100));     // 44: dá a volta, de propósito
```

```figure overflow-ring
Passe do 255 e veja o que cada método decide.
```

O `checked_` devolve um `Option`, que é `Some(valor)` ou `None`. É o jeito de Rust de dizer "talvez não tenha resultado", e ganha um capítulo próprio mais adiante.

## Conversões são explícitas

Rust não converte um tipo numérico em outro sozinho, nem de `i32` para `i64`, em que nada se perderia. Somar um `u8` com um `u32` é erro de compilação. Quem converte é você, com `as`:

```rust
let idade: u8 = 30;
let dias: u32 = idade as u32 * 365;
let nota = 8.7_f64;
println!("{dias} dias");
println!("{}", nota as i32);         // 8: corta a parte decimal
println!("{}", nota.round() as i32); // 9: arredonda antes
println!("{}", 300_i32 as u8);       // 44: guarda só os 8 bits de baixo
```

O `as` nunca falha, e por isso pode perder informação. De um inteiro grande para um pequeno, ele guarda os bits de baixo e descarta os outros; entre um tipo com sinal e um sem sinal do mesmo tamanho, os bits ficam iguais e muda só a leitura. De decimal para inteiro a regra é outra: ele corta a parte decimal e para no limite do tipo.

```figure cast-bits
Entre inteiros, o `as` guarda os bits de baixo e joga fora o resto. Toque num bit para virá-lo.
```

Quando a conversão não perde nada, prefira `u32::from(idade)`, que só compila nesses casos. E divisão entre inteiros dá inteiro: `7 / 2` é `3`. Para ter `3.5`, converta antes de dividir.

## Tuplas e arrays

Uma tupla junta alguns valores, de tipos que podem ser diferentes, num valor só. Os elementos são lidos pela posição ou desmontados com um `let`:

```rust
let ponto: (i32, i32) = (3, -2);
let pessoa = ("Ana", 31, 1.68);
println!("x = {}, y = {}", ponto.0, ponto.1);
let (nome, idade, altura) = pessoa;
println!("{nome}, {idade} anos, {altura} m");
```

Um array tem um número fixo de elementos, todos do mesmo tipo. O tipo dele diz os dois: `[i32; 5]` são cinco `i32`.

```rust
let dias = ["seg", "ter", "qua", "qui", "sex"];
let zeros = [0u8; 4];       // quatro zeros
println!("{} dias, o primeiro é {}", dias.len(), dias[0]);
println!("{:?}", zeros);
```

Ler fora dos limites não lê lixo da memória, como em C: o programa confere o índice e para com um `panic!`.

```rust,should_panic
let notas = [7, 9, 6];
let i = notas.len();
println!("{}", notas[i]);
```

Para listas que crescem, Rust tem o `Vec`, que aparece no capítulo *Vec, String e HashMap*.

## Funções

Funções são declaradas com `fn`, e os nomes seguem o estilo `snake_case`. Cada parâmetro precisa do tipo escrito; o tipo do valor devolvido vem depois de `->`:

```rust
fn area(largura: f64, altura: f64) -> f64 {
    largura * altura
}

fn main() {
    let a = area(2.5, 4.0);
    println!("área: {a}");
}
```

Diferente das variáveis, nas assinaturas de função o compilador não deduz tipos. Isso é de propósito: a assinatura é o contrato da função, e quem a chama sabe o que entra e o que sai sem ler o corpo.

## Instruções e expressões

Repare que `area` não tem `return`. Em Rust, quase tudo é uma **expressão**: produz um valor. Uma conta é uma expressão, uma chamada de função também, e até um bloco entre chaves: o valor do bloco é o da última expressão dentro dele.

```rust
let total = {
    let preco = 40;
    let frete = 12;
    preco + frete
};
println!("{total}");
```

Uma **instrução** faz algo e não produz valor. O `let` é uma instrução, e o ponto e vírgula transforma uma expressão em instrução, descartando o valor dela. É por isso que a última linha do bloco acima não tem ponto e vírgula: ela é o valor do bloco.

```figure block-value
O valor sai pela última linha sem ponto e vírgula.
```

A mesma regra vale para o corpo de uma função. Um ponto e vírgula a mais no fim, e a função passa a não devolver nada:

```rust,compile_fail,E0308
fn dobro(n: i32) -> i32 {
    n * 2;
}

fn main() {
    println!("{}", dobro(4));
}
```

O erro E0308 aparece com um rótulo que explica tudo: *implicitly returns `()` as its body has no tail or `return` expression*. O `()`, chamado unidade, é a tupla vazia, o "valor" de quem não devolve nada. E o `help` aponta o ponto e vírgula para remover.

O `return` existe e serve para sair mais cedo de uma função. No fim do corpo, o estilo de Rust é deixar a última expressão sem ponto e vírgula.

## O if também é uma expressão

Como o `if` produz um valor, ele substitui o operador ternário de outras linguagens:

```rust
fn classificar(nota: f64) -> &'static str {
    if nota >= 7.0 { "aprovado" } else if nota >= 4.0 { "recuperação" } else { "reprovado" }
}

fn main() {
    for nota in [8.5, 5.0, 2.5] {
        println!("{nota}: {}", classificar(nota));
    }
}
```

Os dois lados precisam ter o mesmo tipo: um `if` que dá número num ramo e texto no outro não compila. E a condição precisa ser um `bool`; Rust não trata `0` como falso nem um texto vazio como falso. O tipo `&'static str` do exemplo é o de um texto escrito no código; ele faz sentido depois do capítulo *Referências e empréstimos*, e por ora basta saber que é assim que se devolve um texto fixo.

## Resumo

- Inteiros têm tamanho e sinal no nome (`u8`, `i32`, `usize`); o padrão é `i32`, e o de decimais é `f64`.
- Estouro em modo de depuração é `panic!`; `checked_`, `saturating_` e `wrapping_` dizem o que fazer.
- Conversões entre números são sempre explícitas, com `as` ou `From`.
- Tuplas juntam tipos diferentes; arrays têm tamanho fixo e conferem o índice.
- Funções declaram os tipos dos parâmetros e do retorno.
- Blocos e `if` são expressões; o ponto e vírgula descarta o valor.
