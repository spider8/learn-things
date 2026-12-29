## Um contador atrás de uma referência

Uma consulta ao cache recebe `&self`. Queremos contar os acessos sem exigir que todo leitor tenha acesso exclusivo ao cache. Um campo `Cell<u32>` permite trocar o número através de uma referência compartilhada. O restante da estrutura continua protegido pelas regras habituais.

`get()` entrega uma cópia para tipos `Copy`. `set` substitui o conteúdo e `replace` ainda devolve o valor anterior. Acompanhe o número que cada chamada recebe.

```rust,playground
use std::cell::Cell;

struct Cache {
    acessos: Cell<u32>,
}

impl Cache {
    fn registrar(&self) {
        self.acessos.set(self.acessos.get() + 1);
    }
}

fn main() {
    let cache = Cache { acessos: Cell::new(0) };
    let leitor = &cache;
    leitor.registrar();
    cache.registrar();
    let anterior = cache.acessos.replace(0);
    println!("{anterior} {}", leitor.acessos.get());
}
```

`leitor` continua apontando para o mesmo cache. `anterior` conserva o número 2 mesmo depois de zerarmos o campo. O desenho representa o campo dentro da estrutura.

```memoria
--- registrar() × 2
main
  cache: acessos = 2
  leitor: -> main.cache
--- replace(0)
main
  cache: acessos = 0
  leitor: -> main.cache
  anterior: 2
```

Isso não quebra a promessa do `&`? A promessa existe para proteger quem segura uma referência **para dentro** do valor: se alguém guarda um `&` para o terceiro item de um `Vec`, o `Vec` não pode mudar de lugar. O `Cell` nunca entrega uma referência para dentro de si. Ele só copia o valor para fora ou troca o valor inteiro, e sem ninguém apontando para o conteúdo não há o que ficar inválido.

O que sobra é o perigo de duas threads escreverem ao mesmo tempo, e esse o compilador recusa: um `Cell` não pode ser dividido entre threads.

```rust,compile_fail,E0277
use std::cell::Cell;
use std::thread;

fn main() {
    let acessos = Cell::new(0);
    thread::scope(|s| {
        s.spawn(|| acessos.set(1));
    });
}
```

Chama-se **mutabilidade interior** essa permissão de alterar um valor através de um `&`. Por baixo de todos os tipos que a oferecem há uma peça só, o `UnsafeCell`, que avisa o compilador para não supor que o conteúdo está parado enquanto existe uma referência. Cada tipo em volta dele escolhe um jeito de manter a regra de pé.

Um `Cell<String>` pode receber outro texto com `replace`. Já `get` exigiria copiar o `String`. Para editar um texto ou um vetor no lugar enquanto há vários donos, precisamos de uma referência para dentro, e de outro mecanismo.

## RefCell: a regra conferida ao rodar

Há casos em que o compilador não consegue provar que um empréstimo é seguro, mas você sabe que é. `RefCell<T>` move a regra de um escritor ou vários leitores para o momento em que o programa roda. `borrow()` empresta para ler e `borrow_mut()` para escrever, mesmo com o `RefCell` imutável; se a regra for quebrada, é um pânico em vez de um erro de compilação:

```rust,should_panic
use std::cell::RefCell;

fn main() {
    let saldo = RefCell::new(100);
    let leitura = saldo.borrow();
    *saldo.borrow_mut() -= 30;
    println!("{leitura}");
}
```

Como ele sabe, ao rodar, se alguém está lendo? Ele conta. Ao lado do valor, o `RefCell` guarda um número: zero quando ninguém pegou nada emprestado, positivo com a quantidade de leitores, e -1 quando há um escritor. Cada chamada olha o número antes de responder. Monte o programa e veja o contador:

```figure refcell-flag
O `RefCell` conta os empréstimos vivos e confere a regra a cada chamada.
```

É a mesma regra do capítulo *Referências e empréstimos*, com um número no lugar de uma prova. O número tem preço: um `RefCell<i32>` ocupa 16 bytes, contra 4 do `i32` sozinho, e cada empréstimo é uma conta e uma comparação a mais. Um `Cell<i32>` não tem o que contar e continua com 4 bytes.

## A guarda controla o empréstimo

`borrow()` devolve uma guarda `Ref<T>`. Ela mantém o empréstimo até ser descartada, e é no `drop` dela que o contador volta. O mesmo vale para a guarda exclusiva `RefMut<T>`. Na dúvida, dê à guarda um bloco curto ou descarte-a com `drop`. Copiar o número de dentro deixa você continuar a usá-lo.

Quando a disputa por acesso é uma possibilidade normal, `try_borrow_mut()` devolve `Err` se alguém já estiver lendo ou escrevendo. A tentativa não altera o valor.

```rust
use std::cell::RefCell;

fn main() {
    let saldo = RefCell::new(100);
    let leitura = saldo.borrow();
    let antes = *leitura;
    assert!(saldo.try_borrow_mut().is_err());
    drop(leitura);
    *saldo.borrow_mut() -= 30;
    println!("{antes} {}", saldo.borrow());
}
```

A guarda que dá problema é a que você não vê. Uma guarda criada no meio de uma expressão, sem nome, vive até o fim da instrução. No cabeçalho de um `for`, a instrução é o laço inteiro:

```rust,should_panic
use std::cell::RefCell;

struct Botao {
    cliques: RefCell<Vec<u32>>,
}

impl Botao {
    fn avisar(&self) {
        for clique in self.cliques.borrow().iter() {
            self.ouvinte(*clique);
        }
    }

    fn ouvinte(&self, clique: u32) {
        self.cliques.borrow_mut().push(clique + 1);
    }
}

fn main() {
    let botao = Botao { cliques: RefCell::new(vec![1]) };
    botao.avisar();
}
```

`avisar` ainda está lendo a lista quando `ouvinte` tenta escrever nela: *RefCell already borrowed*. Cada função, sozinha, está certa, e o pânico só aparece quando uma chama a outra. O conserto é tirar de dentro o que você precisa **antes** de chamar alguém: `let copia = self.cliques.borrow().clone();` numa linha só, e o `for` anda na cópia. A guarda morre no ponto e vírgula.

O nome da variável também decide. `let _ = saldo.borrow_mut();` solta a guarda na mesma hora, porque `_` não guarda nada; `let _guarda = saldo.borrow_mut();` a mantém até o fim do bloco.

## Vários donos do mesmo carrinho

Um `Rc` só entrega `&T`, e um `RefCell` transforma um `&` em permissão de escrever. Juntos, eles dão a um valor vários donos que podem alterá-lo, um de cada vez:

```rust
use std::cell::RefCell;
use std::rc::Rc;

fn main() {
    let carrinho = Rc::new(RefCell::new(Vec::new()));
    let da_ana = Rc::clone(&carrinho);
    let do_rui = Rc::clone(&carrinho);

    da_ana.borrow_mut().push("café");
    do_rui.borrow_mut().push("pão");

    println!("{:?}", carrinho.borrow());
}
```

Cada `borrow_mut()` dessas linhas morre no fim da própria instrução, e por isso as duas não se encontram. Use `RefCell` com parcimônia: cada erro que ele aceita compilar vira um pânico possível. Quando dá para reorganizar o código e deixar o compilador conferir, é melhor.

## Como escolher

Todos estes tipos respondem à mesma pergunta, *quem garante que ninguém lê enquanto alguém escreve?*, e a resposta de cada um diz o que acontece quando a regra quebra:

| Tipo | Quem confere | Se a regra quebra | Entre threads |
|---|---|---|---|
| `&mut T` | o compilador | não compila | sim, uma por vez |
| `Cell<T>` | ninguém precisa: ele não empresta | não tem como quebrar | não |
| `RefCell<T>` | um contador, ao rodar | pânico, ou `Err` com `try_` | não |
| `OnceCell<T>` | aceita um valor uma vez só | `set` devolve `Err` | não |
| `Mutex<T>` | uma trava, ao rodar | a outra thread espera | sim |

- Comece com `&mut T` se puder pedir exclusividade na assinatura.
- Use `Cell` para trocar um valor inteiro. Para um contador, leia a cópia, some e grave de volta.
- Use `RefCell` para emprestar o conteúdo. Se uma chamada puder voltar ao mesmo objeto, solte a guarda antes de fazê-la.
- `Rc<RefCell<T>>` é útil em uma única thread. O próximo capítulo apresenta o `Mutex` e as outras ferramentas para atravessar essa fronteira.
