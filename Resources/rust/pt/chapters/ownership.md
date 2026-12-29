## Quem devolve a memória

Todo programa pede memória enquanto roda e, em algum momento, precisa devolvê-la. As linguagens resolvem isso de dois jeitos conhecidos. Em C, quem programa chama `free` à mão, e os erros clássicos vêm daí: esquecer de devolver (vazamento), devolver duas vezes, ou continuar usando o que já foi devolvido. Em Java, Python, Go ou JavaScript, um coletor de lixo procura de tempos em tempos o que ninguém mais usa e devolve sozinho, ao custo de pausas e de memória extra.

Rust faz um terceiro caminho: cada valor tem **um dono**, e a memória é devolvida no momento exato em que o dono deixa de existir. O compilador confere as regras de posse antes de gerar o executável, então não há coletor rodando, e devolver duas vezes ou usar o que já foi devolvido vira erro de compilação. O vazamento fica raro, mas não impossível: o capítulo de `Box`, `Rc` e `Weak` mostra um. Este capítulo é sobre essas regras, que se chamam *ownership*. Elas são a parte de Rust que mais estranha quem chega de outra linguagem, e quase todo erro do compilador nos próximos capítulos vem delas.

## Pilha e heap

Para entender a posse, ajuda saber onde os valores moram. Um programa usa duas regiões de memória.

A **pilha** guarda as variáveis de cada função que está rodando. Quando uma função é chamada, ganha um quadro na pilha com espaço para as suas variáveis; quando termina, o quadro inteiro some de uma vez. É rápida e organizada, mas só cabe o que tem tamanho conhecido na hora de compilar: um `i32` tem 4 bytes, um `bool` tem 1, um array `[u8; 3]` tem 3.

O **heap** guarda o que pode crescer, ou cujo tamanho só se sabe rodando, como um texto que o usuário digitou. O programa pede um pedaço do tamanho necessário e recebe um endereço; esse endereço, um ponteiro, fica na pilha. Isso custa mais: reservar na pilha é somar um número a um registrador, e no heap é procurar um bloco livre, anotá-lo como ocupado e, depois, seguir o ponteiro para chegar aos dados.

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

1. Cada valor tem um dono, que é uma variável ou outro valor.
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

O dono é outro valor quando uma coisa guarda outra. Uma lista de textos, um `Vec<String>`, é dona dos `String` que estão nela, e a variável é dona da lista. A posse forma uma árvore com uma variável na raiz, e descartar a raiz descarta a árvore inteira. Por isso não dá para levar embora um item e deixar o resto como estava:

```rust,compile_fail,E0507
let nomes = vec![String::from("Ana"), String::from("Bia")];
let primeiro = nomes[0];
println!("{primeiro}");
```

O E0507, *cannot move out of index of `Vec<String>`*, diz que a lista ficaria com um buraco: ela ainda se acharia dona de um texto que já é de outro. As saídas são copiar o item com `.clone()`, que você vê logo abaixo, ou só olhar para ele, com o `&` do próximo capítulo.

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

Por que não deixar os dois valendo? Por causa da terceira regra. Se `s1` e `s2` continuassem donos dos mesmos bytes, no fim do escopo os dois os devolveriam, e devolver a mesma memória duas vezes é um dos erros clássicos do C. O estrago aparece depois, quando o mesmo bloco é entregue a dois textos novos:

```figure double-free
Um dono, uma devolução. Com dois donos, o mesmo bloco volta duas vezes para a lista de blocos livres.
```

Os alocadores de hoje costumam perceber o caso mais simples e derrubar o programa na hora, e quando não percebem, o resultado é o da figura. Com um dono só, só um `drop` acontece.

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

A atribuição faz a mesma coisa nos dois casos: copia os bytes que estão na pilha. A diferença é o que esses bytes são. Os quatro bytes de um `i32` são o número inteiro, e copiá-los dá dois números independentes. Os de um `String` são um ponteiro, e copiá-los daria dois donos do mesmo bloco, o caso da figura acima. Por isso o Rust deixa os dois nomes valendo só quando o tipo declara que copiar os bytes basta, implementando a trait `Copy`.

São `Copy` os inteiros, os `f32` e `f64`, o `bool`, o `char`, e tuplas e arrays feitos só de tipos `Copy`, como `(i32, bool)` ou `[u8; 4]`. Um `String` não é, e a mensagem do E0382 diz isso numa nota: *move occurs because `s1` has type `String`, which does not implement the `Copy` trait*. Um tipo seu também pode ser `Copy`, e o compilador confere se a declaração é verdade: ele recusa um tipo com um campo que não é `Copy` (E0204) e um tipo que tem código próprio para rodar no descarte (E0184).

## Quando o valor é descartado

A terceira regra fala do fim do escopo, e ele não é o único momento. Aqui, `Aviso` é um tipo que imprime uma linha ao ser descartado; como se escreve um desses fica para o capítulo de `Box` e `Rc`:

```rust
# struct Aviso(&'static str);
# impl Drop for Aviso {
#     fn drop(&mut self) {
#         println!("adeus, {}", self.0);
#     }
# }
# fn main() {
let _a = Aviso("a");
let mut b = Aviso("b");
println!("criados: {} e {}", _a.0, b.0);
b = Aviso("b novo");         // adeus, b
let _ = Aviso("sem nome");   // adeus, sem nome
println!("fim: {}", b.0);
# }
```

A saída mostra três coisas. Atribuir a uma variável descarta na hora o valor que estava nela. `let _ = …` não guarda nada, e o valor é descartado na mesma linha; `let _a = …`, com um nome, guarda até o fim. E no `}` a ordem é a contrária da criação: primeiro `b`, depois `_a`, porque um valor criado depois pode depender de outro criado antes.

E se o valor só é movido num dos ramos de um `if`? Ao compilar não dá para saber se ele ainda estará lá no fim. O compilador reserva então um bit na pilha, a *drop flag*, que diz se o valor já saiu, e o consulta no `}`.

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

A primeira chamada leva a posse de `saudacao` para dentro de `imprimir`, e o texto é descartado quando ela termina. Na segunda chamada não há mais nada para passar: E0382. A figura junta o que o capítulo mostrou até aqui num programa só:

```figure ownership-line-by-line
Ande linha a linha: quem é o dono de cada bloco do heap, e em que linha ele é devolvido.
```

O mesmo erro aparece num disfarce comum, o laço. Com `for _ in 0..2 { imprimir(saudacao); }` há uma chamada só no código, e a segunda volta encontra a variável vazia. A mensagem do E0382 diz *value moved here, in previous iteration of loop*, e o conserto é não entregar o texto, e sim emprestá-lo.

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
