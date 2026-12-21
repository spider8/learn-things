## O que `async fn` realmente faz

Em Rust, chamar uma função `async fn` **não executa** o corpo dela imediatamente. Ela devolve um valor que implementa a trait `std::future::Future`: uma máquina de estados preguiçosa que só avança quando um executor chama `poll` (ou quando alguém faz `.await`). O desenho acompanha uma `async fn` que recebe `n = 3`, espera uma vez e devolve o dobro:

```memoria
--- criada (ainda não rodou)
main
  fut: Estado::Inicio  n = 3
--- 1º poll() -> Pending
main
  fut: Estado::Aguardando  n = 3
--- 2º poll() -> Ready(6)
main
  fut: Estado::Concluido
  resultado: 6
```

A biblioteca padrão define a trait `Future` e a sintaxe `async`/`await`, mas deixa a escolha do *runtime* (como **Tokio**) fora da `std`. Ainda assim, você pode rodar futuros simples usando um mini executor de poucas linhas na própria `std`:

```rust,playground
use std::future::Future;
use std::pin::pin;
use std::task::{Context, Poll, Waker};

fn executar<F: Future>(fut: F) -> F::Output {
    let mut fut = pin!(fut);
    let mut cx = Context::from_waker(Waker::noop());
    loop {
        if let Poll::Ready(valor) = fut.as_mut().poll(&mut cx) {
            return valor;
        }
    }
}

async fn dobrar(n: i32) -> i32 {
    n * 2
}

async fn soma_dobrada(a: i32, b: i32) -> i32 {
    dobrar(a).await + dobrar(b).await
}

fn main() {
    println!("resultado = {}", executar(soma_dobrada(10, 11)));
}
```

Esse executor é uma demonstração de consulta repetida: ele chama `poll` sem parar até o futuro ficar pronto, ocupando a CPU enquanto espera. O `Waker::noop()` não avisa ninguém, então o laço também não tem o que esperar. Um executor de verdade guarda a tarefa depois de um `Poll::Pending` e só a consulta de novo quando o `Waker` dela for acordado; é por isso que a [documentação de `Future::poll`](https://doc.rust-lang.org/std/future/trait.Future.html#tymethod.poll) exige que um futuro pendente garanta que o waker será acordado quando ele puder avançar.

## Por dentro de `Poll::Pending` e `Poll::Ready`

Cada chamada a `poll` devolve uma de duas respostas:

- `Poll::Pending`: a operação ainda não terminou (por exemplo, um socket esperando bytes da rede); o executor libera a thread para outra tarefa e volta quando o `Waker` acordar o futuro.
- `Poll::Ready(valor)`: o futuro produziu o resultado final e não deve ser consultado novamente.

```rust
use std::future::Future;
use std::pin::{Pin, pin};
use std::task::{Context, Poll, Waker};

struct Contagem(u8);

impl Future for Contagem {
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
    let mut f = pin!(Contagem(2));
    let mut cx = Context::from_waker(Waker::noop());
    for passo in 1..=3 {
        println!("passo {passo}: {:?}", f.as_mut().poll(&mut cx));
    }
}
```

O `Pin` na assinatura responde a um problema. Entre um `.await` e outro, o futuro de uma `async fn` guarda as variáveis locais dentro de si, e uma delas pode ser uma referência a outra. Se ele fosse movido depois de começar, essa referência apontaria para o endereço antigo. `Pin<&mut F>` é a garantia de que o valor não sai mais do lugar, e por isso `poll` só aceita um futuro assim. O `pin!` fixa o futuro na pilha; `Box::pin`, no heap. Tipos sem referência a si mesmos, como `Contagem`, são `Unpin`: neles o `Pin` não restringe nada, e o `self.0 -= 1` compila.

## Concorrência assíncrona com Tokio

Para rede, temporizadores e milhares de tarefas concorrentes em produção, o ecossistema usa o **Tokio**. Num projeto Cargo, adicione `tokio = { version = "1", features = ["full"] }` em `Cargo.toml`:

```rust,ignore
use tokio::time::{Duration, sleep};

async fn tarefa(nome: &str, ms: u64) -> String {
    sleep(Duration::from_millis(ms)).await;
    format!("{nome} terminou em {ms} ms")
}

#[tokio::main]
async fn main() {
    let (a, b) = tokio::join!(tarefa("A", 120), tarefa("B", 80));
    println!("{a}\n{b}");
}
```

- `tokio::join!` avança vários futuros concorrentemente na mesma tarefa e espera todos terminarem.
- `tokio::spawn` agenda uma tarefa independente que pode rodar em outra thread do *pool* (exige `Send + 'static`). Um `Rc` que atravessa um `.await` já basta para o futuro deixar de ser `Send`.
- `tokio::select!` espera o primeiro futuro que ficar pronto e cancela os demais.

> Regra de ouro: nunca chame `std::thread::sleep` nem I/O bloqueante pesado dentro de uma `async fn`. Isso trava a thread inteira do executor. Use `tokio::time::sleep` ou mova trabalho bloqueante para `tokio::task::spawn_blocking`.
