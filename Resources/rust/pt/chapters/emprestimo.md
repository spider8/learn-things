## Usar sem tomar posse

O capítulo anterior terminou com um incômodo: para uma função só ler um `String`, ela precisava tomar a posse e devolvê-la depois. Rust resolve isso com **referências**. Uma referência é um jeito de apontar para um valor sem ser dono dele. Escreve-se com `&`:

```rust
fn tamanho(texto: &String) -> usize {
    texto.len()
}

fn main() {
    let nome = String::from("Ferris");
    let n = tamanho(&nome);
    println!("{nome} tem {n} bytes");   // nome continua valendo
}
```

`&nome` cria uma referência a `nome`, e o tipo do parâmetro, `&String`, diz que a função recebe uma referência a um `String`, não um `String`. Como `tamanho` não é dona do texto, nada é descartado quando ela termina. Criar uma referência se chama **emprestar** (*borrow*): `main` empresta o texto, `tamanho` usa e devolve sem precisar escrever nada.

```memoria
--- dentro de `tamanho`
main
  nome: -> a  len 6, cap 6
tamanho
  texto: -> main.nome
heap
  a: [F e r r i s]
```

A referência é um ponteiro para a variável `nome` na pilha, que por sua vez aponta para o heap. Quando `tamanho` termina, o quadro dela some com a referência dentro, e o texto continua inteiro com o dono.

## Referências que alteram

Uma referência comum só deixa ler. Tentar mudar o valor por ela é erro:

```rust,compile_fail,E0596
fn exclamar(texto: &String) {
    texto.push('!');
}

fn main() {
    let grito = String::from("olha");
    exclamar(&grito);
}
```

E0596, *cannot borrow `*texto` as mutable, as it is behind a `&` reference*. Para alterar, peça uma referência mutável, `&mut`, nos três lugares: a variável precisa ser `mut`, a chamada passa `&mut` e o parâmetro é `&mut String`:

```rust,playground
fn exclamar(texto: &mut String) {
    texto.push('!');
}

fn main() {
    let mut grito = String::from("olha");
    exclamar(&mut grito);
    exclamar(&mut grito);
    println!("{grito}");
}
```

O `&mut` na chamada parece redundante, já que o parâmetro diz o tipo. Ele está ali para quem lê `main`: só de olhar a linha `exclamar(&mut grito)`, dá para saber que `grito` pode sair dela diferente.

## A regra dos empréstimos

Num dado momento, um valor pode ter:

- **qualquer número de referências comuns** (`&`), ou
- **exatamente uma referência mutável** (`&mut`),

mas nunca as duas coisas ao mesmo tempo. Muitos leitores ou um escritor.

Parece uma restrição arbitrária até você ver o que ela impede. Este é o exemplo clássico:

```rust,compile_fail,E0502
let mut notas = vec![7, 9, 4];
let primeira = &notas[0];
notas.push(10);
println!("primeira: {primeira}");
```

O `vec!` cria um `Vec`, uma lista que cresce, e que guarda os itens no heap como um `String` guarda os caracteres. Ele aparece com calma no capítulo de coleções; aqui só importa que `push` acrescenta um item no fim. O erro é o E0502, *cannot borrow `notas` as mutable because it is also borrowed as immutable*.

Por que isso seria perigoso? Quando o `Vec` não tem mais espaço reservado, o `push` pede um pedaço maior de memória, copia os itens para lá e devolve o pedaço antigo. Se o programa compilasse, `primeira` continuaria apontando para o pedaço antigo, que já foi devolvido:

```memoria
--- o que aconteceria se compilasse: depois do `push`
main
  notas: -> b  len 4, cap 6
  primeira: -> a
heap
  a: liberado
  b: [7 9 4 10]
```

A seta vermelha tracejada é um ponteiro para memória liberada, um *dangling pointer*. Em C, ler por ele às vezes funciona, às vezes devolve lixo e às vezes derruba o programa, e o resultado muda de uma execução para outra. Em Rust, o programa não compila. A regra "muitos leitores ou um escritor" é o que garante que ninguém mexa num valor enquanto outra parte do código está olhando para ele.

Duas referências mutáveis ao mesmo tempo também são recusadas, pelo mesmo motivo:

```rust,compile_fail,E0499
let mut placar = String::from("0 x 0");
let a = &mut placar;
let b = &mut placar;
a.push_str(" (intervalo)");
b.push_str(" (fim)");
```

Esse é o E0499, *cannot borrow `placar` as mutable more than once at a time*.

## Até onde vai um empréstimo

Um empréstimo não dura até o fim do bloco. Ele dura do momento em que a referência é criada até o **último uso** dela. Por isso, isto compila:

```rust
let mut notas = vec![7, 9, 4];
let primeira = &notas[0];
println!("primeira: {primeira}");   // último uso de primeira
notas.push(10);                     // o empréstimo já acabou
println!("{notas:?}");
```

É o mesmo código do E0502 com duas linhas trocadas. O compilador vê que `primeira` não é usada depois do `println!` e considera o empréstimo encerrado ali. Esse comportamento tem nome, *non-lexical lifetimes*, e muitas vezes o conserto de um erro de empréstimo é só isso: terminar de usar a referência antes de alterar o valor.

O `{notas:?}` com dois pontos e interrogação imprime o `Vec` inteiro no formato de depuração, `[7, 9, 4, 10]`. Ele funciona com quase todos os tipos da biblioteca padrão.

## Uma referência não vive mais que o dono

A outra metade da segurança é que uma referência nunca pode sobreviver ao valor para onde aponta. Uma função que tenta devolver uma referência a uma variável dela mesma não compila:

```rust,compile_fail,E0106
fn saudacao() -> &String {
    let texto = String::from("oi");
    &texto
}

fn main() {
    println!("{}", saudacao());
}
```

Quando `saudacao` termina, `texto` sai de escopo e o `String` é descartado. A referência devolvida apontaria para nada. O erro é o E0106, *missing lifetime specifier*, e a mensagem fala em *lifetimes*, o assunto de um capítulo mais adiante. Por enquanto, o conserto é o do capítulo anterior: devolver o `String` inteiro, com a posse, em vez de uma referência a ele.

## Quando usar cada um

Ao escrever o tipo de um parâmetro, pergunte o que a função faz com o valor:

- Só lê? `&T`. É o caso mais comum.
- Altera, mas quem chamou continua dono? `&mut T`.
- Guarda o valor, devolve ou o consome? `T`, com a posse.

Uma `&T` é `Copy`: passar a mesma referência a duas funções copia o ponteiro, e ela continua valendo. Uma `&mut T` não é, porque duas cópias dela seriam dois escritores.

E quando o compilador recusar um empréstimo, antes de recorrer a `.clone()`, veja se dá para reordenar o código para que a referência termine de ser usada antes da alteração. Na maior parte das vezes, dá.
