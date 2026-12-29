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

A exigência é geral: o que vai para um `spawn` não pode ter nada emprestado com prazo. Ela aparece na assinatura como `'static`, e explica o erro seguinte de quem começa. Uma fatia recebida como parâmetro também é um empréstimo, e o `move` só moveria a referência:

```rust,compile_fail,E0521
use std::thread;

fn soma(numeros: &[i32]) -> i32 {
    let t = thread::spawn(move || numeros.iter().sum::<i32>());
    t.join().unwrap()
}

fn main() {
    println!("{}", soma(&[1, 2, 3]));
}
```

O `join` está ali, mas a assinatura do `spawn` não sabe disso. Para emprestar é preciso a ferramenta da próxima seção.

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
    let dados = vec![2, 4, 6, 8];
    let (esquerda, direita) = dados.split_at(2);
    let soma = thread::scope(|s| {
        let a = s.spawn(|| esquerda.iter().sum::<i32>());
        let b = s.spawn(|| direita.iter().sum::<i32>());
        a.join().unwrap() + b.join().unwrap()
    });
    println!("{dados:?} => {soma}");
}
```

```memoria
main
  dados: -> v  Vec
worker A
  esquerda: -> v[0]  len 2
worker B
  direita: -> v[2]  len 2
heap
  v: [2 4 6 8]
```

## Mensagens entre threads

Um jeito de threads trabalharem juntas é mandar valores umas para as outras por um **canal**. `mpsc::channel()` devolve as duas pontas: quem envia (`tx`) e quem recebe (`rx`). O nome diz o que cabe em cada uma: *multiple producer, single consumer*, vários que mandam e um só que recebe. Por isso o `tx` pode ser clonado e o `rx` não. Enviar um valor move a posse dele para o outro lado:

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

Cada thread ganha um clone do `tx`. O `rx.iter()` entrega cada mensagem e termina quando todos os `tx` foram descartados; por isso o `drop(tx)` do original. A ordem de chegada varia, e o `sort` deixa a saída sempre igual. Acompanhe uma ordem possível, e depois tire o `drop(tx)`:

```figure channel-queue
O `iter` acaba quando não há mais ninguém que possa mandar.
```

A fila desse canal não tem limite. Se quem produz é mais rápido que quem consome, ela cresce até acabar a memória. `mpsc::sync_channel(2)` cria uma fila de dois lugares, e o terceiro `send` espera até alguém tirar um item.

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

O resultado é sempre 8000. Para ver o que a trava evita, separe o `+= 1` no que ele é: ler o número, somar um, escrever de volta. Seja você quem decide qual thread anda, e tente perder uma soma:

```figure lost-update
Somar um são três passos: ler, somar, escrever. Sem trava, outro pode entrar no meio.
```

Isso acontece de verdade. Com 8 threads somando 100 mil vezes cada, lendo e escrevendo em operações separadas, uma execução deu 161.733 no lugar de 800.000, e cada execução dá outro número. Em Rust, o caminho mais curto até esse erro não compila. Um `Arc` sozinho, como o `Rc`, só entrega `&T`:

```rust,compile_fail,E0594
use std::sync::Arc;
use std::thread;

fn main() {
    let contador = Arc::new(0);
    let mut c = Arc::clone(&contador);
    thread::spawn(move || {
        *c += 1;
    })
    .join()
    .unwrap();
    println!("{contador}");
}
```

Uma trava tem o seu próprio perigo. Quem a segura e fica esperando outra coisa pode estar esperando justamente quem espera por ela. Com duas travas, basta que duas threads as peguem em ordens diferentes. Esse impasse é um *deadlock*:

```figure deadlock-two-locks
Duas travas em ordem contrária: cada uma espera pela outra. Na mesma ordem, não.
```

O `join` entra na mesma conta: solte a guarda antes de esperar por outra thread, que pode precisar daquela trava para terminar. E guarde a guarda numa variável com nome, porque `let _ = m.lock();` a soltaria na mesma linha. O compilador trata esse caso como erro.

## Outras peças

O `Mutex` resolve quase tudo, e às vezes há algo mais justo para o caso:

| Peça | Quando usar |
|---|---|
| `AtomicU32` e parentes | um número só: `n.fetch_add(1, Ordering::Relaxed)` lê, soma e escreve num passo indivisível, sem trava |
| `RwLock<T>` | muita leitura e pouca escrita: vários leem juntos, e quem escreve fica sozinho |
| `Condvar` | esperar uma condição sem ficar perguntando: a thread dorme até outra avisar |
| `LazyLock<T>` | um valor global montado no primeiro uso, uma vez só, mesmo que várias threads cheguem juntas |

O contador da seção anterior ficaria melhor com o primeiro deles:

```rust
use std::sync::atomic::{AtomicU32, Ordering};
use std::thread;

fn main() {
    let contador = AtomicU32::new(0);
    thread::scope(|s| {
        for _ in 0..8 {
            s.spawn(|| {
                for _ in 0..1000 {
                    contador.fetch_add(1, Ordering::Relaxed);
                }
            });
        }
    });
    println!("{}", contador.into_inner());
}
```

Para dividir uma lista grande entre os núcleos da máquina, os projetos costumam usar a crate Rayon, que troca `iter()` por `par_iter()` e cuida das threads.

Ao testar concorrência, confira os resultados depois dos `join` ou do fechamento do canal. Um atraso fixo não garante que alguém terminou.

## Send e Sync

O compilador sabe o que pode ir para outra thread por duas traits que ele implementa sozinho. `Send`: a posse do valor pode passar para outra thread. `Sync`: várias threads podem ter uma referência a ele ao mesmo tempo. As duas são uma ideia só, porque `T` é `Sync` exatamente quando `&T` é `Send`.

Uma struct é `Send` se todos os campos dela são, e o mesmo com `Sync`. Por isso quase tudo é as duas coisas, e o que interessa são as exceções:

| Tipo | `Send` | `Sync` | Por quê |
|---|---|---|---|
| `i32`, `String`, `Vec<i32>` | sim | sim | por uma `&` ninguém os altera |
| `Rc<T>` | não | não | a contagem é uma soma comum, que duas threads perderiam |
| `Cell<T>`, `RefCell<T>` | sim | não | mudam por uma `&`, sem trava |
| `Arc<T>` | se `T` for as duas | se `T` for as duas | conta sem se perder, mas não protege o valor |
| `Mutex<T>` | se `T` for `Send` | se `T` for `Send` | uma thread de cada vez |
| `MutexGuard<T>` | não | se `T` for `Sync` | quem travou é quem destrava |

A linha do `Arc` explica por que `Arc<RefCell<T>>` não serve e `Arc<Mutex<T>>` sim. Um `Rc` não é nenhuma das duas, e tentar mandá-lo para uma thread é um erro de compilação:

```rust,compile_fail,E0277
use std::rc::Rc;
use std::thread;

fn main() {
    let dado = Rc::new(5);
    let outra = Rc::clone(&dado);
    thread::spawn(move || println!("{outra}")).join().unwrap();
}
```

É o que se chama de *concorrência sem medo*: duas escritas ao mesmo tempo ou um dado liberado enquanto outra thread o usa viram erros de compilação. O que o compilador não vê é a lógica: um deadlock, ou uma conta que depende de qual thread chegou primeiro, continua sendo problema seu.

## Resumo

- `thread::spawn(move || …)` roda numa thread nova; `join` espera o resultado. Para emprestar, use `thread::scope`.
- Canais (`mpsc`) mandam valores entre threads; `Arc<Mutex<T>>` compartilha um valor que todas podem alterar, uma de cada vez.
- Somar sem trava perde contagens; travas pegas em ordens diferentes podem prender todo mundo.
- `Send` e `Sync` deixam o compilador recusar o que não é seguro entre threads.
