## Threads

Uma **thread** roda um pedaço do programa ao mesmo tempo que o resto. `thread::spawn` recebe uma closure e a roda numa thread nova; o `join` espera ela terminar e devolve um `Result` com o retorno da closure ou o pânico da thread:

```rust
use std::thread;

fn main() {
    let numeros = vec![1, 2, 3, 4];
    let soma = thread::spawn(move || numeros.iter().sum::<i32>());
    println!("calculando ao mesmo tempo");
    println!("soma: {}", soma.join().unwrap());
}
```

O `move` não é enfeite. A thread nova pode continuar rodando depois que a função que a criou terminou, então uma referência emprestada da pilha dela poderia ficar solta. Sem o `move`, a closure só pegaria `numeros` emprestado, e o compilador recusa:

```rust,compile_fail,E0373
use std::thread;

fn main() {
    let numeros = vec![1, 2, 3, 4];
    let soma = thread::spawn(|| numeros.iter().sum::<i32>());
    println!("soma: {}", soma.join().unwrap());
}
```

A ordem em que threads diferentes imprimem não é garantida: duas execuções do mesmo programa podem intercalar as linhas de outro jeito.

No primeiro exemplo, `move` entrega o vetor à closure. O desenho mostra os dois contextos de execução. Os quatro números ficam no mesmo bloco durante a transferência.

```memoria
--- Antes de spawn
main
  numeros: -> v  Vec
heap
  v: [1 2 3 4]
--- Durante a soma
main
  numeros: movido
  soma: JoinHandle
worker
  numeros: -> v  Vec
heap
  v: [1 2 3 4]
```

## Emprestar com um prazo

Às vezes você só quer ler uma lista em paralelo e continuar com ela depois. `thread::scope` garante que as threads criadas no escopo terminem antes de ele devolver o controle. Assim, elas podem pegar emprestados dados que vivem além do escopo. Guarde os dois handles antes de esperar pelo primeiro resultado.

```rust,playground
use std::thread;

fn main() {
    let data = vec![2, 4, 6, 8];
    let (left, right) = data.split_at(2);
    let sum = thread::scope(|s| {
        let a = s.spawn(|| left.iter().sum::<i32>());
        let b = s.spawn(|| right.iter().sum::<i32>());
        a.join().unwrap() + b.join().unwrap()
    });
    println!("{data:?} => {sum}");
}
```

```memoria
main
  data: -> v  Vec
worker A
  left: -> v[0]  len 2
worker B
  right: -> v[2]  len 2
heap
  v: [2 4 6 8]
```

## Mensagens entre threads

Um jeito de threads trabalharem juntas é mandar valores umas para as outras por um **canal**. `mpsc::channel()` devolve as duas pontas: quem envia (`tx`) e quem recebe (`rx`). Enviar um valor move a posse dele para o outro lado:

```rust
use std::sync::mpsc;
use std::thread;

fn main() {
    let (tx, rx) = mpsc::channel();

    for id in 1..=3 {
        let tx = tx.clone();
        thread::spawn(move || {
            tx.send(id * 10).unwrap();
        });
    }
    drop(tx);

    let mut recebidos: Vec<i32> = rx.iter().collect();
    recebidos.sort();
    println!("{recebidos:?}");
}
```

Cada thread ganha um clone do `tx`. O `rx.iter()` entrega cada mensagem e termina quando todos os `tx` foram descartados; por isso o `drop(tx)` do original. A ordem de chegada varia, e o `sort` deixa a saída sempre igual.

## Estado compartilhado: Arc e Mutex

O outro jeito é várias threads usarem o mesmo valor. Duas peças fazem isso com segurança:

- `Mutex<T>` deixa uma thread de cada vez mexer no valor. `lock()` espera a vez e devolve um acesso exclusivo, que libera a trava quando sai de escopo. O `unwrap` depois dele trata de um caso só: se uma thread entrou em pânico com a trava na mão, o `Mutex` fica *envenenado* e o `lock()` devolve `Err`.
- `Arc<T>` é o `Rc` para threads: a contagem de donos é feita com operações atômicas, que não se embaralham quando duas threads contam ao mesmo tempo.

```rust
use std::sync::{Arc, Mutex};
use std::thread;

fn main() {
    let contador = Arc::new(Mutex::new(0));
    let mut threads = Vec::new();

    for _ in 0..8 {
        let contador = Arc::clone(&contador);
        threads.push(thread::spawn(move || {
            for _ in 0..1000 {
                *contador.lock().unwrap() += 1;
            }
        }));
    }
    for t in threads {
        t.join().unwrap();
    }
    println!("{}", *contador.lock().unwrap());
}
```

O resultado é sempre 8000. Sem o `Mutex`, duas threads poderiam ler o mesmo valor, somar um e escrever o mesmo resultado, e contagens se perderiam. Em Rust esse programa sem trava nem compila.

Imagine duas threads do exemplo com um incremento cada. O desenho mostra o instante em que A tem a trava. B pode já ter seu próprio `Arc`, mas só terá acesso ao número depois que A liberar a guarda.

```memoria
main
  contador: -> m  Arc
worker A
  contador: -> m  Arc + guard
worker B
  contador: -> m  Arc
heap
  m: Mutex(1)
```

Solte a guarda antes de esperar outra thread com `join`. Se ela precisar da mesma trava para terminar, ambas ficarão esperando. Esse impasse é um *deadlock*. Ao testar concorrência, confira os resultados depois dos `join` ou do fechamento do canal. Evite usar um atraso fixo como garantia de término.

## Send e Sync

O compilador sabe o que pode ir para outra thread por duas traits que ele implementa sozinho: `Send` (a posse pode passar para outra thread) e `Sync` (dá para compartilhar uma referência entre threads). Um `Rc` não é nenhuma das duas, porque a contagem dele não é atômica, e tentar mandá-lo para uma thread é um erro de compilação:

```rust,compile_fail,E0277
use std::rc::Rc;
use std::thread;

fn main() {
    let dado = Rc::new(5);
    let outra = Rc::clone(&dado);
    thread::spawn(move || println!("{outra}")).join().unwrap();
}
```

Um `RefCell` fica no meio do caminho: pode mudar de thread, mas não ser compartilhado, porque a conferência dele também não é atômica. Entre threads, quem faz o papel dele é o `Mutex`.

É o que se chama de *concorrência sem medo*: duas escritas ao mesmo tempo ou um dado liberado enquanto outra thread o usa viram erros de compilação. O que o compilador não vê é a lógica: um deadlock, ou uma conta que depende de qual thread chegou primeiro, continua sendo problema seu.

## Resumo

- `thread::spawn(move || …)` roda numa thread nova; `join` espera o resultado.
- Canais (`mpsc`) mandam valores entre threads; `Arc<Mutex<T>>` compartilha um valor que todas podem alterar, uma de cada vez.
- `Send` e `Sync` deixam o compilador recusar o que não é seguro entre threads.
