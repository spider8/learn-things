## Quem devolve a memória

Todo programa pede memória enquanto roda e, em algum momento, precisa devolvê-la. As linguagens resolvem isso de dois jeitos conhecidos. Em C, quem programa chama `free` à mão, e os erros clássicos vêm daí: esquecer de devolver (vazamento), devolver duas vezes, ou continuar usando o que já foi devolvido. Em Java, Python, Go ou JavaScript, um coletor de lixo procura de tempos em tempos o que ninguém mais usa e devolve sozinho, ao custo de pausas e de memória extra.

Rust faz um terceiro caminho: cada valor tem **um dono**, e a memória é devolvida no momento exato em que o dono deixa de existir. O compilador confere as regras de posse antes de gerar o executável, então não há coletor rodando, e devolver duas vezes ou usar o que já foi devolvido vira erro de compilação. O vazamento fica raro, mas não impossível: o capítulo de `Box`, `Rc` e `Weak` mostra um. Este capítulo é sobre essas regras, que se chamam *ownership*. Elas são a parte de Rust que mais estranha quem chega de outra linguagem, e quase todo erro do compilador nos próximos capítulos vem delas.

## Pilha e heap

Para entender a posse, ajuda saber onde os valores moram. Um programa usa duas regiões de memória.

A **pilha** guarda as variáveis de cada função que está rodando. Quando uma função é chamada, ganha um quadro na pilha com espaço para as suas variáveis; quando termina, o quadro inteiro some de uma vez. É rápida e organizada, mas só cabe o que tem tamanho conhecido na hora de compilar: um `i32` tem 4 bytes, um `bool` tem 1, um array `[u8; 3]` tem 3.

O **heap** guarda o que pode crescer, ou cujo tamanho só se sabe rodando, como um texto que o usuário digitou. O programa pede um pedaço do tamanho necessário e recebe um endereço; esse endereço, um ponteiro, fica na pilha.

O `String` é o exemplo que vamos usar o capítulo inteiro. Os caracteres ficam no heap, e na pilha fica uma estrutura pequena, de tamanho fixo: o ponteiro para os caracteres, o comprimento (`len`) e quanto espaço já está reservado (`cap`).

```rust
let ano = 2024;
let nome = String::from("Ferris");
println!("{nome}, {ano}");
```

```memoria
main
  ano: 2024
  nome: -> a  len 6, cap 6
heap
  a: [F e r r i s]
```

O desenho mostra a memória logo depois das duas linhas. `ano` mora inteiro na pilha. `nome` tem uma parte em cada lugar: o ponto azul é o ponteiro, e a seta mostra para onde ele aponta.

## As três regras

1. Cada valor tem um dono, que é uma variável.
2. Cada valor tem só um dono por vez.
3. Quando o dono sai do escopo, o valor é descartado e a memória dele é devolvida.

A terceira você já viu acontecer sem perceber. No fim de um bloco, as variáveis criadas nele deixam de existir; se uma delas é dona de um `String`, o Rust chama ali mesmo o código que devolve os caracteres ao sistema. Esse código se chama `drop`, e é o compilador que o encaixa, no lugar certo, sem você escrever nada.

```rust
{
    let aviso = String::from("temporário");
    println!("{aviso}");
}   // aviso sai do escopo: os bytes no heap são devolvidos aqui
// aviso não existe mais
```

## Move: a posse muda de mão

A segunda regra é a que surpreende. Veja o que acontece quando um `String` é atribuído a outra variável:

```rust,compile_fail,E0382
let s1 = String::from("ferrugem");
let s2 = s1;
println!("{s1} e {s2}");
```

O erro é o E0382, *borrow of moved value: `s1`*. A linha `let s2 = s1;` não copia os caracteres; ela copia só a parte da pilha (ponteiro, `len` e `cap`) e **transfere a posse** para `s2`. A partir dali, `s1` não vale mais. Isso se chama *move*:

```memoria
--- antes de `let s2 = s1;`
main
  s1: -> a  len 8, cap 8
heap
  a: [f e r r u g e m]
--- depois
main
  s1: movido
  s2: -> a  len 8, cap 8
heap
  a: [f e r r u g e m]
```

Por que não deixar os dois valendo? Por causa da terceira regra. Se `s1` e `s2` continuassem donos dos mesmos bytes, no fim do escopo os dois tentariam devolvê-los, e devolver a mesma memória duas vezes é exatamente um dos erros do C. Com um dono só, só um `drop` acontece.

O move é barato: são três números copiados, qualquer que seja o tamanho do texto. E ele acontece em todo lugar onde um valor vai de um nome para outro, inclusive na chamada de uma função.

## Clone: quando você quer uma cópia de verdade

Se você quer dois textos independentes, peça a cópia com `.clone()`:

```rust
let original = String::from("ferrugem");
let copia = original.clone();
println!("{original} e {copia}");
```

```memoria
main
  original: -> a  len 8, cap 8
  copia: -> b  len 8, cap 8
heap
  a: [f e r r u g e m]
  b: [f e r r u g e m]
```

Agora há dois pedaços no heap, cada um com o seu dono. O `clone` custa o que o texto custa: um texto de um milhão de caracteres é um milhão de caracteres copiados. Por isso ele é sempre explícito em Rust. Quando você vir `.clone()` num código, é uma cópia que alguém decidiu fazer, e vale perguntar se precisava. No próximo capítulo aparece o jeito de usar um valor sem copiá-lo nem tomá-lo para si.

## Copy: quando a atribuição copia

Com números, nada disso acontece:

```rust
let a = 10;
let b = a;
println!("{a} e {b}");
```

O tipo de `a` é `i32`. Ele implementa a trait `Copy`, que permite ao Rust copiar o valor na atribuição e manter os dois nomes válidos. O que decide isso é a implementação de `Copy`. Só olhar o tamanho do valor ou onde ele está guardado pode enganar.

São `Copy` os inteiros, os `f32` e `f64`, o `bool`, o `char`, e tuplas e arrays feitos só de tipos `Copy`, como `(i32, bool)` ou `[u8; 4]`. Um `String` é dono do seu buffer e não implementa `Copy`. Na dúvida, o compilador diz: a mensagem do E0382 traz uma nota *move occurs because `s1` has type `String`, which does not implement the `Copy` trait*.

## Funções também recebem a posse

Passar um valor para uma função é como atribuí-lo a uma variável: um `String` é movido para o parâmetro, e um `i32` é copiado.

```rust,compile_fail,E0382
fn imprimir(texto: String) {
    println!("{texto}");
}   // texto sai do escopo: o String é descartado aqui

fn main() {
    let saudacao = String::from("bom dia");
    imprimir(saudacao);
    imprimir(saudacao);
}
```

A primeira chamada leva a posse de `saudacao` para dentro de `imprimir`, e o texto é descartado quando ela termina. Na segunda chamada não há mais nada para passar: E0382. No desenho, o momento dentro da primeira chamada mostra os dois quadros na pilha, o de `main` e o de `imprimir`:

```memoria
--- dentro da primeira chamada de `imprimir`
main
  saudacao: movido
imprimir
  texto: -> a  len 7, cap 7
heap
  a: [b o m · d i a]
--- de volta ao main
main
  saudacao: movido
heap
  a: liberado
```

O caminho de volta também existe: uma função pode devolver um valor, e a posse vai junto para quem chamou. Uma função que precisa de um `String` e quer devolvê-lo depois pode receber e devolver:

```rust
fn exclamar(mut texto: String) -> String {
    texto.push('!');
    texto
}

fn main() {
    let grito = String::from("olha");
    let grito = exclamar(grito);
    println!("{grito}");
}
```

Funciona, mas fica cansativo quando a função só quer **ler** o texto e devolver outra coisa, como o tamanho. Teríamos de devolver uma tupla com o texto e o resultado só para não perdê-lo. O próximo capítulo resolve isso com referências: emprestar um valor em vez de entregá-lo.

## Resumo

- Cada valor tem um dono; quando o dono sai do escopo, o valor é descartado.
- Atribuir ou passar para uma função **move** o valor: o nome antigo deixa de valer.
- `.clone()` faz uma cópia completa, e custa o tamanho do valor.
- Atribuir um valor de um tipo que implementa `Copy` faz uma cópia implícita. O nome original continua válido.
- O erro que acompanha tudo isso é o E0382, uso depois de mover.
