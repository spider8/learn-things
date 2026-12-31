## Usar sem tomar posse

O capítulo anterior terminou com um incômodo: para uma função só ler um `String`, ela precisava tomar a posse e devolvê-la depois. Rust resolve isso com **referências**. Uma referência é um jeito de apontar para um valor sem ser dono dele. Escreve-se com `&`:

```rust
fn length(text: &String) -> usize {
    text.len()
}

fn main() {
    let name = String::from("Ferris");
    let n = length(&name);
    println!("{name} tem {n} bytes");   // nome continua valendo
}
```

`&name` cria uma referência a `name`, e o tipo do parâmetro, `&String`, diz que a função recebe uma referência a um `String`, não um `String`. Como `length` não é dona do texto, nada é descartado quando ela termina. Criar uma referência se chama **emprestar** (*borrow*): `main` empresta o texto, `length` usa e devolve sem precisar escrever nada.

```memoria
--- dentro de `length`
main
  name: -> a  len 6, cap 6
length
  text: -> main.name
heap
  a: [F e r r i s]
```

A referência é um ponteiro para a variável `name` na pilha, que por sua vez aponta para o heap. Quando `length` termina, o quadro dela some com a referência dentro, e o texto continua inteiro com o dono.

## Referências que alteram

Uma referência comum só deixa ler. Tentar mudar o valor por ela é erro:

```rust,compile_fail,E0596
fn exclaim(text: &String) {
    text.push('!');
}

fn main() {
    let shout = String::from("olha");
    exclaim(&shout);
}
```

E0596, *cannot borrow `*text` as mutable, as it is behind a `&` reference*. Para alterar, peça uma referência mutável, `&mut`, nos três lugares: a variável precisa ser `mut`, a chamada passa `&mut` e o parâmetro é `&mut String`:

```rust,playground
fn exclaim(text: &mut String) {
    text.push('!');
}

fn main() {
    let mut shout = String::from("olha");
    exclaim(&mut shout);
    exclaim(&mut shout);
    println!("{shout}");
}
```

O `&mut` na chamada parece redundante, já que o parâmetro diz o tipo. Ele está ali para quem lê `main`: só de olhar a linha `exclaim(&mut shout)`, dá para saber que `shout` pode sair dela diferente.

## A regra dos empréstimos

Num dado momento, um valor pode ter:

- **qualquer número de referências comuns** (`&`), ou
- **exatamente uma referência mutável** (`&mut`),

mas nunca as duas coisas ao mesmo tempo. Muitos leitores ou um escritor.

Parece uma restrição arbitrária até você ver o que ela impede. Este é o exemplo clássico:

```rust,compile_fail,E0502
let mut grades = vec![7, 9, 4];
let first = &grades[0];
grades.push(10);
println!("primeira: {first}");
```

O `vec!` cria um `Vec`, uma lista que cresce, e que guarda os itens no heap como um `String` guarda os caracteres. Ele aparece com calma no capítulo *Vec, String e HashMap*; aqui só importa que `push` acrescenta um item no fim. O erro é o E0502, *cannot borrow `grades` as mutable because it is also borrowed as immutable*.

Por que isso seria perigoso? Quando o `Vec` não tem mais espaço reservado, o `push` pede um pedaço maior de memória, copia os itens para lá e devolve o pedaço antigo. Se o programa compilasse, `first` continuaria apontando para o pedaço antigo:

```figure push-moves-the-buffer
O `push` pode mudar os itens de lugar, e `first` ficaria apontando para o lugar antigo.
```

Um ponteiro para memória devolvida se chama *dangling pointer*. Em C, ler por ele às vezes funciona, às vezes devolve lixo e às vezes derruba o programa, e o resultado muda de uma execução para outra. Em Rust, o programa não compila, mesmo quando sobra espaço e nada mudaria de lugar: a regra protege do pior caso, porque a capacidade só se conhece rodando.

Duas referências mutáveis ao mesmo tempo também são recusadas:

```rust,compile_fail,E0499
let mut score = String::from("0 x 0");
let a = &mut score;
let b = &mut score;
a.push_str(" (intervalo)");
b.push_str(" (fim)");
```

Esse é o E0499, *cannot borrow `score` as mutable more than once at a time*. Neste programa, `a` e `b` apontam para a variável `score`, que fica onde está mesmo que o texto mude de bloco, e as duas escritas dariam certo. A regra existe pelos outros casos. Um escritor pode guardar um ponteiro para dentro do texto enquanto o outro o faz crescer e mudar de bloco. Se cada um estivesse numa thread, os dois escreveriam no mesmo byte ao mesmo tempo, uma corrida de dados. E o compilador otimiza contando com a regra: como ninguém mais mexe no que está atrás de uma `&mut`, ele pode guardar o valor num registrador em vez de reler a memória.

O que a regra proíbe são dois escritores no **mesmo** lugar. Dois campos diferentes de uma struct podem ter uma `&mut` cada um, porque o compilador os vê separados. Com os itens de um `Vec` ele não vê: `&mut grades[0]` e `&mut grades[1]` dão E0499, já que um índice pode ser qualquer número. Para isso existe `split_at_mut`, que corta a lista em duas partes que não se cruzam:

```rust
let mut grades = [7, 9, 4, 10];
let (start, end) = grades.split_at_mut(2);
start[0] = end[1];
end[0] += 1;
println!("{grades:?}");   // [10, 9, 5, 10]
```

## Até onde vai um empréstimo

Um empréstimo não dura até o fim do bloco. Ele dura do momento em que a referência é criada até o **último uso** dela:

```figure borrow-lifelines
A barra é a vida da referência: do `&` até o último uso.
```

O segundo programa da figura, inteiro, compila:

```rust
let mut grades = vec![7, 9, 4];
let first = &grades[0];
println!("primeira: {first}");   // último uso de primeira
grades.push(10);                     // o empréstimo já acabou
println!("{grades:?}");
```

É o mesmo código do E0502 com duas linhas trocadas. Esse comportamento tem nome, *non-lexical lifetimes*, e muitas vezes o conserto de um erro de empréstimo é só isso: terminar de usar a referência antes de alterar o valor.

O `{grades:?}` com dois pontos e interrogação imprime o `Vec` inteiro no formato de depuração, `[7, 9, 4, 10]`. Ele funciona com quase todos os tipos da biblioteca padrão.

Dois casos esticam a barra sem que o último uso apareça no código. O primeiro é o laço da figura: o `for` usa a referência a cada volta. O segundo são os valores que fazem algo ao ser descartados: o descarte conta como uso, e o empréstimo vai até o `}`. É assim com a trava de um `Mutex`, que você vai encontrar no capítulo *Threads e comunicação*.

## Uma referência não vive mais que o dono

A outra metade da segurança é que uma referência nunca pode sobreviver ao valor para onde aponta. Aqui, `r` nasce fora do bloco e passa a apontar para um texto que só existe dentro dele:

```rust,compile_fail,E0597
let r;
{
    let text = String::from("oi");
    r = &text;
}
println!("{r}");
```

O erro é o E0597, *`text` does not live long enough*. No `}`, `text` sai de escopo e o `String` é descartado; o `println!` leria memória devolvida. A mensagem mostra as três linhas que importam: onde o empréstimo começou, onde o dono foi descartado e onde a referência ainda é usada.

Uma função que devolve uma referência a uma variável dela mesma tem o mesmo defeito, porque a variável acaba junto com a função. O número é outro, E0515, *cannot return reference to local variable*. O conserto é o do capítulo anterior: devolver o `String` inteiro, com a posse, em vez de uma referência a ele. O capítulo *Lifetimes* volta a esse caso.

## Quando usar cada um

Ao escrever o tipo de um parâmetro, pergunte o que a função faz com o valor:

- Só lê? `&T`. É o caso mais comum.
- Altera, mas quem chamou continua dono? `&mut T`.
- Guarda o valor, devolve ou o consome? `T`, com a posse.

Uma `&T` é `Copy`: passar a mesma referência a duas funções copia o ponteiro, e ela continua valendo. Uma `&mut T` não é, porque duas cópias dela seriam dois escritores. Mesmo assim, dá para passar uma `&mut` a duas funções, uma depois da outra:

```rust
fn exclaim(text: &mut String) {
    text.push('!');
}

fn insist(text: &mut String) {
    exclaim(text);
    exclaim(text);   // texto ainda vale
}

fn main() {
    let mut shout = String::from("olha");
    insist(&mut shout);
    println!("{shout}");
}
```

Ao passar `text`, o Rust não o entrega: ele cria a partir dele um empréstimo novo e mais curto, como se você escrevesse `&mut *text`, e `text` fica parado até esse empréstimo acabar. Isso se chama *reborrow*, reempréstimo. Numa atribuição simples ele não acontece: `let other = text;` move a referência, e usar `text` depois é o E0382.

E quando o compilador recusar um empréstimo, antes de recorrer a `.clone()`, veja se dá para reordenar o código para que a referência termine de ser usada antes da alteração. Na maior parte das vezes, dá. Há um caso famoso em que não dá, e o código está certo: procurar uma chave num mapa com `get_mut`, devolver o que achou e, se não achou, inserir. O compilador ainda o recusa, com E0499, e o método `entry`, do capítulo *Vec, String e HashMap*, resolve em uma linha.
