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

O `soma(resto)` recebe um `&Box<Lista>` onde a função pede `&Lista`, e funciona: o compilador segue o ponteiro sozinho quando os tipos pedem, o que se chama *deref coercion*. Isso vale para todo tipo que implementa a trait `Deref`, que diz a que valor o ponteiro leva: `Box`, `Rc`, `Vec` e `String` a implementam. É por isso que um `&String` passa onde se pede `&str`.

Uma lista assim serve para aprender, e cobra caro se for longa. Descartar o primeiro item descarta o segundo, que descarta o terceiro, uma chamada dentro da outra: com 200 mil itens, este programa estoura a pilha ao terminar, compilado sem otimização. Quem precisa de uma lista de verdade usa `Vec` ou desmonta os elos num laço.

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

Para descartar antes, use a função `drop(valor)`, que toma a posse e deixa o valor sair de escopo ali. O método `drop` em si não pode ser chamado direto, o que evita liberar a mesma coisa duas vezes.

A ordem de tudo isso é definida, e às vezes importa. As variáveis de um bloco saem na ordem **contrária** à da criação, porque a última pode depender das primeiras. O que está dentro de um valor sai na ordem **direta**: os campos de uma struct como foram declarados, os itens de um `Vec` do primeiro ao último.

```rust
# #![allow(dead_code)]
struct Parte(&'static str);

impl Drop for Parte {
    fn drop(&mut self) {
        println!("sai {}", self.0);
    }
}

struct Carro {
    motor: Parte,
    rodas: Vec<Parte>,
}

fn main() {
    let _carro = Carro { motor: Parte("motor"), rodas: vec![Parte("roda 1"), Parte("roda 2")] };
    let _chave = Parte("chave");
    println!("fim do main");
}
```

Sai `chave`, criada por último, e depois o carro por dentro: `motor`, `roda 1`, `roda 2`. Dois casos saem antes do fim do bloco. Ao atribuir um valor novo a uma variável, o antigo é descartado na hora. E `let _ = abrir();` não guarda o que a função devolveu, então ele morre ali mesmo; já `let _x = abrir();` cria uma variável comum, que vive até o fim. Com uma variável à direita, `let _ = valor;` não faz nada: nem move o valor, nem o descarta.

Nada disso é só sobre memória. O `drop` é onde um arquivo se fecha, uma trava é solta e uma conexão termina, e por isso a ordem conta: um arquivo deve fechar antes de a pasta temporária dele ser apagada.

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

A contagem mora no heap, junto do valor, e é por isso que qualquer um dos donos a encontra. O bloco tem ainda uma segunda contagem, a dos **vínculos fracos**. `Rc::downgrade` cria um `Weak<T>`, que sabe chegar ao valor mas não é dono dele: não o mantém vivo. Para usar o valor por um `Weak`, chame `upgrade()`, que devolve um `Rc` temporário, ou `None` se o valor já se foi. Acompanhe as duas contagens, com uma `Playlist` que avisa quando é descartada:

```figure rc-counts
Cada `Rc` soma um à contagem que mora junto do valor; no zero, o valor é descartado.
```

Dividir um valor tem uma condição: ninguém pode alterá-lo. Um `Rc` só entrega `&T`, porque com vários donos nada garante que não haja alguém lendo.

```rust,compile_fail,E0596
use std::rc::Rc;

fn main() {
    let nome = Rc::new(String::from("Favoritas"));
    let da_ana = Rc::clone(&nome);
    nome.push('!');
    println!("{da_ana}");
}
```

Há duas saídas no próprio `Rc`. `Rc::get_mut` devolve `Some(&mut T)` só quando há um dono, e `Rc::make_mut` copia o valor se houver mais de um, e altera a cópia. Para que vários donos alterem o **mesmo** valor é preciso outra ferramenta, a do próximo capítulo.

## Weak e os ciclos

Pense numa pasta que guarda os filhos. Se cada filho guardar um `Rc` para a pasta, pai e filho mantêm um ao outro vivos mesmo depois que o resto do programa já não usa nenhum dos dois. O Rust permite esse ciclo. O contador de cada um fica acima de zero e a memória fica retida.

```figure rc-cycle
Troque a volta por `Weak` e veja quem é descartado.
```

A pasta deve manter os filhos vivos, e o caminho de volta usa `Weak`. É uma decisão sobre quem é dono de quem, e ela vem antes do código. Para montar esse par de verdade falta alterar a lista de um pai que já está num `Rc`, o que o próximo capítulo resolve.

Este programa pergunta por um valor antes e depois de ele ser descartado. Antes de executar, preveja as duas linhas.

```rust,playground
use std::rc::{Rc, Weak};

fn main() {
    let valor = Rc::new(42);
    let vinculo: Weak<i32> = Rc::downgrade(&valor);
    println!("{:?}", vinculo.upgrade());
    drop(valor);
    println!("{:?}", vinculo.upgrade());
}
```

O primeiro `println!` imprime `Some(42)`. O `Rc` temporário morre no fim dessa instrução. Depois de `drop(valor)` o valor já foi descartado. O vínculo fraco mantém apenas a alocação com os metadados necessários para detectar esse estado.

Experimente guardar `let outro = vinculo.upgrade();` antes de `drop(valor)`. Imprima `outro` no fim. Por que a segunda consulta agora funciona?

## Resumo

- `Box` dá um tamanho conhecido ao elo de uma estrutura recursiva.
- Variáveis são descartadas da última à primeira; campos e itens, do primeiro ao último.
- `Rc::clone` compartilha o valor, só para leitura. O último dono forte determina quando ele é descartado.
- `Weak` permite consultar uma relação que pode ter expirado. Escolha a direção de posse antes de montar uma árvore.
