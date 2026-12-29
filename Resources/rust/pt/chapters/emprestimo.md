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

O `vec!` cria um `Vec`, uma lista que cresce, e que guarda os itens no heap como um `String` guarda os caracteres. Ele aparece com calma no capítulo *Vec, String e HashMap*; aqui só importa que `push` acrescenta um item no fim. O erro é o E0502, *cannot borrow `notas` as mutable because it is also borrowed as immutable*.

Por que isso seria perigoso? Quando o `Vec` não tem mais espaço reservado, o `push` pede um pedaço maior de memória, copia os itens para lá e devolve o pedaço antigo. Se o programa compilasse, `primeira` continuaria apontando para o pedaço antigo:

```figure push-moves-the-buffer
O `push` pode mudar os itens de lugar, e `primeira` ficaria apontando para o lugar antigo.
```

Um ponteiro para memória devolvida se chama *dangling pointer*. Em C, ler por ele às vezes funciona, às vezes devolve lixo e às vezes derruba o programa, e o resultado muda de uma execução para outra. Em Rust, o programa não compila, mesmo quando sobra espaço e nada mudaria de lugar: a regra protege do pior caso, porque a capacidade só se conhece rodando.

Duas referências mutáveis ao mesmo tempo também são recusadas:

```rust,compile_fail,E0499
let mut placar = String::from("0 x 0");
let a = &mut placar;
let b = &mut placar;
a.push_str(" (intervalo)");
b.push_str(" (fim)");
```

Esse é o E0499, *cannot borrow `placar` as mutable more than once at a time*. Neste programa, `a` e `b` apontam para a variável `placar`, que fica onde está mesmo que o texto mude de bloco, e as duas escritas dariam certo. A regra existe pelos outros casos. Um escritor pode guardar um ponteiro para dentro do texto enquanto o outro o faz crescer e mudar de bloco. Se cada um estivesse numa thread, os dois escreveriam no mesmo byte ao mesmo tempo, uma corrida de dados. E o compilador otimiza contando com a regra: como ninguém mais mexe no que está atrás de uma `&mut`, ele pode guardar o valor num registrador em vez de reler a memória.

O que a regra proíbe são dois escritores no **mesmo** lugar. Dois campos diferentes de uma struct podem ter uma `&mut` cada um, porque o compilador os vê separados. Com os itens de um `Vec` ele não vê: `&mut notas[0]` e `&mut notas[1]` dão E0499, já que um índice pode ser qualquer número. Para isso existe `split_at_mut`, que corta a lista em duas partes que não se cruzam:

```rust
let mut notas = [7, 9, 4, 10];
let (comeco, fim) = notas.split_at_mut(2);
comeco[0] = fim[1];
fim[0] += 1;
println!("{notas:?}");   // [10, 9, 5, 10]
```

## Até onde vai um empréstimo

Um empréstimo não dura até o fim do bloco. Ele dura do momento em que a referência é criada até o **último uso** dela:

```figure borrow-lifelines
A barra é a vida da referência: do `&` até o último uso.
```

O segundo programa da figura, inteiro, compila:

```rust
let mut notas = vec![7, 9, 4];
let primeira = &notas[0];
println!("primeira: {primeira}");   // último uso de primeira
notas.push(10);                     // o empréstimo já acabou
println!("{notas:?}");
```

É o mesmo código do E0502 com duas linhas trocadas. Esse comportamento tem nome, *non-lexical lifetimes*, e muitas vezes o conserto de um erro de empréstimo é só isso: terminar de usar a referência antes de alterar o valor.

O `{notas:?}` com dois pontos e interrogação imprime o `Vec` inteiro no formato de depuração, `[7, 9, 4, 10]`. Ele funciona com quase todos os tipos da biblioteca padrão.

Dois casos esticam a barra sem que o último uso apareça no código. O primeiro é o laço da figura: o `for` usa a referência a cada volta. O segundo são os valores que fazem algo ao ser descartados: o descarte conta como uso, e o empréstimo vai até o `}`. É assim com a trava de um `Mutex`, que você vai encontrar no capítulo *Threads e comunicação*.

## Uma referência não vive mais que o dono

A outra metade da segurança é que uma referência nunca pode sobreviver ao valor para onde aponta. Aqui, `r` nasce fora do bloco e passa a apontar para um texto que só existe dentro dele:

```rust,compile_fail,E0597
let r;
{
    let texto = String::from("oi");
    r = &texto;
}
println!("{r}");
```

O erro é o E0597, *`texto` does not live long enough*. No `}`, `texto` sai de escopo e o `String` é descartado; o `println!` leria memória devolvida. A mensagem mostra as três linhas que importam: onde o empréstimo começou, onde o dono foi descartado e onde a referência ainda é usada.

Uma função que devolve uma referência a uma variável dela mesma tem o mesmo defeito, porque a variável acaba junto com a função. O número é outro, E0515, *cannot return reference to local variable*. O conserto é o do capítulo anterior: devolver o `String` inteiro, com a posse, em vez de uma referência a ele. O capítulo *Lifetimes* volta a esse caso.

## Quando usar cada um

Ao escrever o tipo de um parâmetro, pergunte o que a função faz com o valor:

- Só lê? `&T`. É o caso mais comum.
- Altera, mas quem chamou continua dono? `&mut T`.
- Guarda o valor, devolve ou o consome? `T`, com a posse.

Uma `&T` é `Copy`: passar a mesma referência a duas funções copia o ponteiro, e ela continua valendo. Uma `&mut T` não é, porque duas cópias dela seriam dois escritores. Mesmo assim, dá para passar uma `&mut` a duas funções, uma depois da outra:

```rust
fn exclamar(texto: &mut String) {
    texto.push('!');
}

fn reforcar(texto: &mut String) {
    exclamar(texto);
    exclamar(texto);   // texto ainda vale
}

fn main() {
    let mut grito = String::from("olha");
    reforcar(&mut grito);
    println!("{grito}");
}
```

Ao passar `texto`, o Rust não o entrega: ele cria a partir dele um empréstimo novo e mais curto, como se você escrevesse `&mut *texto`, e `texto` fica parado até esse empréstimo acabar. Isso se chama *reborrow*, reempréstimo. Numa atribuição simples ele não acontece: `let outra = texto;` move a referência, e usar `texto` depois é o E0382.

E quando o compilador recusar um empréstimo, antes de recorrer a `.clone()`, veja se dá para reordenar o código para que a referência termine de ser usada antes da alteração. Na maior parte das vezes, dá. Há um caso famoso em que não dá, e o código está certo: procurar uma chave num mapa com `get_mut`, devolver o que achou e, se não achou, inserir. O compilador ainda o recusa, com E0499, e o método `entry`, do capítulo *Vec, String e HashMap*, resolve em uma linha.
