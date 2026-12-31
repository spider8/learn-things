## Esperar sem prender uma thread

Um servidor de bate-papo com dez mil pessoas conectadas passa quase o tempo todo sem fazer nada: cada conexão espera que alguém escreva. Com o que você viu até aqui, cada espera ocupa uma thread. Cada thread criada por `std::thread` reserva 2 MiB de pilha por padrão, e dez mil delas reservam 20 GB de endereços; e a cada mensagem o sistema operacional precisa parar uma thread e retomar outra.

Com `async`, o que espera é um valor de algumas dezenas ou centenas de bytes, chamado de *futuro*, e uma thread só cuida de milhares deles: enquanto um espera, ela anda com outro. O preço é que a função deixa de ser uma chamada comum, e alguém no programa precisa dizer a cada futuro quando continuar.

Isso resolve **espera**, não conta. Comprimir um vídeo ou somar um bilhão de números ocupa o processador do começo ao fim, e aí o que ajuda são as threads do capítulo *Threads e comunicação*.

## O que `async fn` realmente faz

Chamar uma `async fn` **não executa** o corpo dela. A chamada devolve na hora um valor que implementa a trait `std::future::Future`, e o corpo só anda quando alguém chama o método `poll` desse valor. Cada `poll` avança até o corpo terminar ou até ele precisar esperar por algo, e responde qual dos dois aconteceu.

Para ver isso sem rede nem relógio, este programa tem uma `Pause`, um futuro que pede para esperar na primeira consulta e fica pronto na segunda. O `main` faz o papel de quem consulta:

```rust,playground
use std::future::Future;
use std::pin::{Pin, pin};
use std::task::{Context, Poll, Waker};

struct Pause(bool);

impl Future for Pause {
    type Output = ();

    fn poll(mut self: Pin<&mut Self>, cx: &mut Context<'_>) -> Poll<()> {
        if self.0 {
            return Poll::Ready(());
        }
        self.0 = true;
        cx.waker().wake_by_ref();
        Poll::Pending
    }
}

async fn double(n: i32) -> i32 {
    println!("começa com {n}");
    Pause(false).await;
    println!("retoma com {n}");
    n * 2
}

fn main() {
    let mut fut = pin!(double(3));
    let waker = Waker::noop();
    let mut cx = Context::from_waker(waker);
    let r = fut.as_mut().poll(&mut cx);
    println!("{r:?}");
    let r = fut.as_mut().poll(&mut cx);
    println!("{r:?}");
}
```

`Poll::Pending` quer dizer "ainda não", e `Poll::Ready(6)` traz o resultado. Por que a segunda consulta continua do meio da função, com o `n` ainda valendo 3, se entre uma e outra o `main` rodou outras linhas? Ande pelo programa e repare na pilha e em `fut`:

```figure async-state-machine
Uma `async fn` vira um valor que lembra onde parou e o que ainda vai usar.
```

O compilador transforma a função numa **máquina de estados**: um enum com uma variante para cada lugar em que ela pode estar parada, e em cada variante só as variáveis que ainda serão usadas dali em diante. O quadro da pilha existe enquanto o `poll` roda e some quando ele volta. O que precisa atravessar um `.await` mora dentro do futuro.

Daí sai uma conta que vale fazer: o tamanho de um futuro é o da maior dessas variantes. Troque o que atravessa a pausa:

```figure future-size
O que ainda será usado depois do `.await` ocupa lugar dentro do futuro. A barra está em escala.
```

## O que o `.await` faz

Um futuro pode esperar por outro, e é para isso que serve o `.await`. Dentro de uma `async fn`, `double(a).await` é um laço escondido: ele consulta o futuro de dentro; se a resposta é `Ready(v)`, a expressão vale `v` e o corpo segue; se é `Pending`, a função de fora também devolve `Pending` a quem a consultou. O "ainda não" sobe assim de futuro em futuro até quem começou tudo, e a thread fica livre sem que nenhuma função no caminho precise saber por quê.

Quem começa tudo é o **executor**, o laço que chama `poll` no futuro de fora. A biblioteca padrão define a trait `Future` e a sintaxe, e deixa o executor por sua conta ou por conta de uma biblioteca, como o **Tokio**. Um de poucas linhas já roda futuros simples:

```rust,playground
use std::future::Future;
use std::pin::pin;
use std::task::{Context, Poll, Waker};

fn block_on<F: Future>(fut: F) -> F::Output {
    let mut fut = pin!(fut);
    let mut cx = Context::from_waker(Waker::noop());
    loop {
        if let Poll::Ready(value) = fut.as_mut().poll(&mut cx) {
            return value;
        }
    }
}

async fn double(n: i32) -> i32 {
    n * 2
}

async fn sum_doubled(a: i32, b: i32) -> i32 {
    double(a).await + double(b).await
}

fn main() {
    println!("resultado = {}", block_on(sum_doubled(10, 11)));
}
```

Esse executor é uma demonstração de consulta repetida: ele chama `poll` sem parar até o futuro ficar pronto, ocupando a CPU enquanto espera. O `Waker::noop()` não avisa ninguém, então o laço também não tem o que esperar.

## Por dentro de `Poll::Pending` e `Poll::Ready`

Cada chamada a `poll` devolve uma de duas respostas, e cada uma é uma promessa:

- `Poll::Ready(value)`: acabou, aqui está o resultado. O futuro não deve ser consultado de novo.
- `Poll::Pending`: ainda não, **e eu aviso quando valer a pena perguntar de novo**. O aviso é o `Waker` que vem dentro do `Context`: antes de responder `Pending`, o futuro o entrega a quem vai saber que a espera acabou, ou, se já pode continuar, o aciona na hora com `wake_by_ref()`.

```rust
use std::future::Future;
use std::pin::{Pin, pin};
use std::task::{Context, Poll, Waker};

struct Countdown(u8);

impl Future for Countdown {
    type Output = &'static str;

    fn poll(mut self: Pin<&mut Self>, cx: &mut Context<'_>) -> Poll<Self::Output> {
        if self.0 == 0 {
            Poll::Ready("pronto")
        } else {
            self.0 -= 1;
            cx.waker().wake_by_ref();
            Poll::Pending
        }
    }
}

fn main() {
    let mut f = pin!(Countdown(2));
    let mut cx = Context::from_waker(Waker::noop());
    for step in 1..=3 {
        println!("passo {step}: {:?}", f.as_mut().poll(&mut cx));
    }
}
```

Um executor de verdade confia nesse aviso. Depois de um `Pending` ele tira a tarefa da fila e, com a fila vazia, põe a própria thread para dormir. Quando o `Waker` é acionado, a tarefa volta para a fila e só então é consultada. Compare com o executor daqui de cima:

```figure executor-and-waker
Quem devolve `Pending` tem de garantir que alguém chame o `wake`.
```

É por isso que a [documentação de `Future::poll`](https://doc.rust-lang.org/std/future/trait.Future.html#tymethod.poll) exige que um futuro pendente cuide do aviso. Um futuro que responde `Pending` e esquece dele funciona no executor que consulta sem parar e fica parado para sempre num executor de verdade.

O `Pin` na assinatura responde a um problema. Entre um `.await` e outro, o futuro de uma `async fn` guarda as variáveis locais dentro de si, e uma delas pode ser uma referência a outra. Se ele fosse movido depois de começar, essa referência apontaria para o endereço antigo. `Pin<&mut F>` é a garantia de que o valor não sai mais do lugar, e por isso `poll` só aceita um futuro assim. O `pin!` fixa o futuro na pilha; `Box::pin`, no heap. Tipos sem referência a si mesmos, como `Countdown`, são `Unpin`: neles o `Pin` não restringe nada, e o `self.0 -= 1` compila.

## Concorrência assíncrona com Tokio

Para rede, temporizadores e milhares de tarefas concorrentes em produção, o ecossistema usa o **Tokio**. Ele é uma crate, que não vem com o Rust, e por isso o exemplo abaixo não tem **Executar** aqui. Para rodá-lo, copie-o para o Rascunho, escolha **Cargo** no lugar de **rustc** e, na aba `Cargo.toml`, ponha `tokio = { version = "1", features = ["full"] }` debaixo da linha `[dependencies]`. Na primeira vez o Cargo baixa a crate, e precisa de internet; sem a dependência, o compilador responde E0433, *cannot find module or crate `tokio`*, e também E0752, *`main` function is not allowed to be `async`*, porque é o `#[tokio::main]` que transforma este `main` num comum:

```rust,ignore
use tokio::time::{Duration, sleep};

async fn task(name: &str, ms: u64) -> String {
    sleep(Duration::from_millis(ms)).await;
    format!("{name} terminou em {ms} ms")
}

#[tokio::main]
async fn main() {
    let (a, b) = tokio::join!(task("A", 120), task("B", 80));
    println!("{a}\n{b}");
}
```

As duas tarefas terminam em 120 ms, e não em 200. O que faz as esperas correrem juntas é alguém consultar os dois futuros, e é fácil escrever um código que parece fazer isso e não faz. Mude o jeito de esperar e os tempos:

```figure join-timeline
Só o `join!` e o `spawn` fazem duas esperas correrem ao mesmo tempo.
```

- `tokio::join!` consulta vários futuros na mesma tarefa e espera todos terminarem.
- `tokio::spawn` cria uma tarefa independente, que pode continuar em outra thread do *pool*. Por isso ele exige `Send + 'static`: o futuro inteiro, com tudo o que atravessa um `.await`, precisa poder mudar de thread.
- `tokio::select!` espera o primeiro futuro que ficar pronto e **cancela** os demais.

Cancelar um futuro é só descartá-lo: ele para no `.await` em que estava, as variáveis que guardava passam pelo `drop`, e o resto do corpo nunca roda. O que ele já fez continua feito. Uma tarefa que grava o cabeçalho, espera e grava o conteúdo pode ser cancelada no meio e deixar só o cabeçalho no arquivo.

## A trava que atravessa um `.await`

A exigência de `Send` aparece cedo, e quase sempre pelo mesmo motivo: uma guarda de `std::sync::Mutex` viva durante um `.await`. A guarda precisa ser solta na thread que a pegou, então ela não é `Send`, e o futuro que a guarda dentro de si também não. Esta `schedule` pede o mesmo que o `tokio::spawn`:

```rust,compile_fail
# use std::future::Future;
# use std::pin::Pin;
# use std::task::{Context, Poll};
#
# struct Pause(bool);
#
# impl Future for Pause {
#     type Output = ();
#     fn poll(mut self: Pin<&mut Self>, cx: &mut Context<'_>) -> Poll<()> {
#         if self.0 { return Poll::Ready(()); }
#         self.0 = true;
#         cx.waker().wake_by_ref();
#         Poll::Pending
#     }
# }
use std::sync::Mutex;

static TOTAL: Mutex<i32> = Mutex::new(0);

async fn record(n: i32) {
    let mut total = TOTAL.lock().unwrap();
    *total += n;
    Pause(false).await;
}

fn schedule<F: Future + Send + 'static>(_future: F) {}

fn main() {
    schedule(record(1));
}
```

O erro, *future cannot be sent between threads safely*, aponta o `.await` e a guarda viva nele. O compilador olha o bloco em que a variável foi declarada, e um `drop(total)` antes da pausa não o convence: ponha as duas linhas da trava num bloco próprio, que termina antes do `.await`. Isso também evita um defeito que o compilador não vê, o de segurar a trava durante a espera inteira enquanto as outras tarefas ficam na porta.

> Regra de ouro: nunca chame `std::thread::sleep` nem I/O bloqueante pesado dentro de uma `async fn`. Isso trava a thread inteira do executor, e com ela todas as tarefas que estavam na fila. Use `tokio::time::sleep` ou mova o trabalho bloqueante para `tokio::task::spawn_blocking`.
