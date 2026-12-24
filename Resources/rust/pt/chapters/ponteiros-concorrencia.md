## Ponteiros que são donos

Quem deve liberar o valor quando ele deixa de ser usado? Uma referência empresta um valor. Um `Box<T>` assume a posse e um `Rc<T>` permite dividi-la. Vamos acompanhar o que acontece quando o último dono vai embora.

## Box: um valor no heap

`Box<T>` guarda um valor no heap e deixa na pilha só o ponteiro:

```rust
fn main() {
    let b = Box::new(5);
    println!("{}", *b + 1);
}
```

O `*b` segue o ponteiro até o valor, como numa referência. Guardar um `i32` no heap não tem motivo; o `Box` serve para três situações: um valor grande que você quer mover sem copiar os bytes, um valor cujo tipo só se conhece pela trait que ele implementa (`Box<dyn Trait>`), e um tipo que contém a si mesmo.

O último é o que exige o `Box`. Uma lista encadeada é um item seguido de outra lista, ou o fim:

```rust,compile_fail,E0072
enum Lista {
    Item(i32, Lista),
    Fim,
}

fn main() {}
```

Para reservar espaço para uma `Lista`, o compilador precisa do tamanho dela, que inclui o de uma `Lista`, que inclui o de uma `Lista`… O tamanho seria infinito. Um `Box<Lista>` tem sempre o tamanho de um ponteiro, e a recursão passa a ficar no heap:

```rust
enum Lista {
    Item(i32, Box<Lista>),
    Fim,
}

use Lista::{Fim, Item};

fn soma(lista: &Lista) -> i32 {
    match lista {
        Item(valor, resto) => valor + soma(resto),
        Fim => 0,
    }
}

fn main() {
    let lista = Item(1, Box::new(Item(2, Box::new(Item(3, Box::new(Fim))))));
    println!("{}", soma(&lista));
}
```

Na memória, só o primeiro `Item` fica na pilha. Cada `Box` guarda o endereço do item seguinte no heap, desenhado logo abaixo:

```memoria
main
  lista: -> a  Item(1, Box)
heap
  a: Item(2, Box ↓)
  b: Item(3, Box ↓)
  c: Fim
```

O `soma(resto)` recebe um `&Box<Lista>` onde a função pede `&Lista`, e funciona: o compilador segue o ponteiro sozinho quando os tipos pedem, o que se chama *deref coercion*. É o mesmo mecanismo que deixa passar um `&String` onde se pede `&str`.

## Drop: o que acontece no fim

Quando um dono sai de escopo, o Rust chama o `drop` do valor, e é ali que `Box`, `String` e `Vec` devolvem a memória. Um tipo seu pode fazer algo nesse momento implementando a trait `Drop`:

```rust
struct Arquivo {
    nome: &'static str,
}

impl Drop for Arquivo {
    fn drop(&mut self) {
        println!("fechando {}", self.nome);
    }
}

fn main() {
    let _a = Arquivo { nome: "a.txt" };
    let b = Arquivo { nome: "b.txt" };
    println!("trabalhando");
    drop(b);
    println!("b já foi");
}
```

As variáveis são descartadas na ordem contrária à da criação, no fim do bloco. Para descartar antes, use a função `drop(valor)`, que toma a posse e deixa o valor sair de escopo ali. O método `drop` em si não pode ser chamado direto, o que evita liberar a mesma coisa duas vezes.

## Rc: mais de um dono

Às vezes um valor não tem um dono óbvio: vários pedaços do programa o usam, e ele deve viver enquanto algum deles precisar. `Rc<T>` (*reference counted*) conta os donos. `Rc::clone` não copia o valor: cria mais um dono e soma um na contagem. Quando o último dono sai de escopo, o valor é liberado.

```rust
use std::rc::Rc;

struct Playlist {
    nome: String,
}

fn main() {
    let favoritas = Rc::new(Playlist { nome: String::from("Favoritas") });
    let da_ana = Rc::clone(&favoritas);
    println!("{} tem {} donos", da_ana.nome, Rc::strong_count(&favoritas));
    {
        let do_rui = Rc::clone(&favoritas);
        println!("agora {}", Rc::strong_count(&do_rui));
    }
    println!("de volta a {}", Rc::strong_count(&favoritas));
}
```

Escrever `Rc::clone(&x)` em vez de `x.clone()` é costume: deixa claro que é só a contagem, não uma cópia cara.

Durante o bloco, três variáveis chegam à mesma playlist. O desenho omite o buffer do nome para destacar a contagem de donos.

```memoria
--- Dentro do bloco
main
  favoritas: -> p
  da_ana: -> p
  do_rui: -> p
heap
  p: Playlist · 3 Rc
--- Depois do bloco
main
  favoritas: -> p
  da_ana: -> p
heap
  p: Playlist · 2 Rc
```

## Weak e os ciclos

Pense numa pasta que guarda os filhos. Se cada filho guardar um `Rc` para a pasta, pai e filho mantêm um ao outro vivos mesmo depois que o resto do programa já não usa nenhum dos dois. O Rust permite esse ciclo. O contador de cada um fica acima de zero e a memória fica retida.

A pasta deve manter os filhos vivos. O caminho de volta pode usar `Weak<T>`. `Rc::downgrade` cria esse vínculo sem somar um dono forte. `upgrade()` tenta obter um `Rc` temporário e devolve `None` se o valor já foi descartado. Antes de executar, preveja as duas linhas.

```rust,playground
use std::rc::{Rc, Weak};

fn main() {
    let data = Rc::new(42);
    let link: Weak<i32> = Rc::downgrade(&data);
    println!("{:?}", link.upgrade());
    drop(data);
    println!("{:?}", link.upgrade());
}
```

O primeiro `println!` imprime `Some(42)`. O `Rc` temporário morre no fim dessa instrução. Depois de `drop(data)` o valor já foi descartado. O vínculo fraco mantém apenas a alocação com os metadados necessários para detectar esse estado.

```memoria
--- Rc::downgrade
main
  data: -> a  Rc
  link: -> a  Weak
heap
  a: 42 · 1 Rc · 1 Weak
--- drop(data): o valor foi descartado
main
  data: movido
  link: -> a  Weak
heap
  a: 0 Rc · 1 Weak
```

Experimente guardar `let extra = link.upgrade();` antes de `drop(data)`. Imprima `extra` no fim. Por que a segunda consulta agora funciona?

## Resumo

- `Box` dá um tamanho conhecido ao elo de uma estrutura recursiva.
- `Rc::clone` compartilha o valor. O último dono forte determina quando ele é descartado.
- `Weak` permite consultar uma relação que pode ter expirado. Escolha a direção de posse antes de montar uma árvore.
