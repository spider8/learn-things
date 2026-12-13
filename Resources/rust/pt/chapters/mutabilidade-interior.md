## Um contador atrás de uma referência

Uma consulta ao cache recebe `&self`. Queremos contar os acessos sem exigir que todo leitor tenha acesso exclusivo ao cache. Um campo `Cell<u32>` permite trocar o número através de uma referência compartilhada. O restante da estrutura continua protegido pelas regras habituais.

`get()` entrega uma cópia para tipos `Copy`. `set` substitui o conteúdo e `replace` ainda devolve o valor anterior. Acompanhe o número que cada chamada recebe.

```rust,playground
use std::cell::Cell;

struct Cache {
    hits: Cell<u32>,
}

impl Cache {
    fn hit(&self) {
        self.hits.set(self.hits.get() + 1);
    }
}

fn main() {
    let cache = Cache { hits: Cell::new(0) };
    let reader = &cache;
    reader.hit();
    cache.hit();
    let previous = cache.hits.replace(0);
    println!("{previous} {}", reader.hits.get());
}
```

`reader` continua apontando para o mesmo cache. `previous` conserva o número 2 mesmo depois de zerarmos o campo. O desenho representa o campo dentro da estrutura.

```memoria
--- hit() × 2
main
  cache: hits = 2
  reader: -> main.cache
--- replace(0)
main
  cache: hits = 0
  reader: -> main.cache
  previous: 2
```

Um `Cell<String>` pode receber outro texto com `replace`. Já `get` exigiria copiar o `String`. Para editar um texto ou um vetor no lugar enquanto há vários donos, precisamos de outro mecanismo.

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

## A guarda controla o empréstimo

`borrow()` devolve uma guarda `Ref<T>`. Ela mantém o empréstimo até ser descartada. O mesmo vale para a guarda exclusiva `RefMut<T>`. Na dúvida, dê à guarda um bloco curto ou descarte-a com `drop`. Copiar o número de dentro deixa você continuar a usá-lo.

Quando a disputa por acesso é uma possibilidade normal, `try_borrow_mut()` devolve `Err` se alguém já estiver lendo ou escrevendo. A tentativa não altera o valor.

```rust
use std::cell::RefCell;

fn main() {
    let balance = RefCell::new(100);
    let read = balance.borrow();
    let before = *read;
    assert!(balance.try_borrow_mut().is_err());
    drop(read);
    *balance.borrow_mut() -= 30;
    println!("{before} {}", balance.borrow());
}
```

```memoria
--- borrow()
main
  balance: RefCell(100)
  read: -> main.balance  Ref
  before: 100
--- drop(read)
main
  balance: RefCell(100)
  before: 100
--- -= 30
main
  balance: RefCell(70)
  before: 100
```

## Vários donos do mesmo carrinho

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

Use `RefCell` com parcimônia: cada erro que ele aceita compilar vira um pânico possível. Quando dá para reorganizar o código e deixar o compilador conferir, é melhor.

## Como escolher

- Comece com `&mut T` se puder pedir exclusividade na assinatura.
- Use `Cell` para trocar um valor inteiro. Para um contador, leia a cópia, some e grave de volta.
- Use `RefCell` para emprestar o conteúdo. Se uma chamada puder voltar ao mesmo objeto, solte a guarda antes de fazê-la.
- `Rc<RefCell<T>>` é útil em uma única thread. O próximo capítulo apresenta as ferramentas para atravessar essa fronteira.
