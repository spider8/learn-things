## What `async fn` actually does

In Rust, calling an `async fn` does **not** run its body right away. It returns a value implementing `std::future::Future`: a lazy state machine that only makes progress when an executor polls it (or when another async function `.await`s it).

```memoria
--- created (not yet polled)
main
  fut: State::Start  n = 3
--- 1st poll() -> Pending
main
  fut: State::Waiting  n = 2
--- 2nd poll() -> Ready(6)
main
  fut: State::Done
  result: 6
```

The standard library defines the `Future` trait and `async`/`await` syntax while leaving the runtime choice (such as **Tokio**) outside `std`. Even so, you can run simple futures with an eight-line executor using `std` alone:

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
    println!("result = {}", block_on(sum_doubled(10, 11)));
}
```

This executor is a busy-polling demonstration: it calls `poll` nonstop until the future is ready, keeping the CPU busy while it waits. `Waker::noop()` notifies no one, so the loop has nothing to wait for either. A real executor parks the task after a `Poll::Pending` and polls it again only once its `Waker` is woken; that is why the [`Future::poll` documentation](https://doc.rust-lang.org/std/future/trait.Future.html#tymethod.poll) requires a pending future to arrange for the waker to be woken when it can make progress.

## Inside `Poll::Pending` and `Poll::Ready`

Each call to `poll` returns one of two answers:

- `Poll::Pending`: the operation is not finished yet (for example, a socket waiting for network bytes); the executor frees the thread for other tasks and resumes once the `Waker` fires.
- `Poll::Ready(value)`: the future produced its final value and must not be polled again.

```rust
use std::future::Future;
use std::pin::{Pin, pin};
use std::task::{Context, Poll, Waker};

struct Countdown(u8);

impl Future for Countdown {
    type Output = &'static str;

    fn poll(mut self: Pin<&mut Self>, cx: &mut Context<'_>) -> Poll<Self::Output> {
        if self.0 == 0 {
            Poll::Ready("done")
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
        println!("step {step}: {:?}", f.as_mut().poll(&mut cx));
    }
}
```

## Async concurrency with Tokio

For networking, timers and thousands of concurrent tasks in production, the ecosystem uses **Tokio**. In a Cargo project, add `tokio = { version = "1", features = ["full"] }` to `Cargo.toml`:

```rust,ignore
use tokio::time::{Duration, sleep};

async fn task(name: &str, ms: u64) -> String {
    sleep(Duration::from_millis(ms)).await;
    format!("{name} finished in {ms} ms")
}

#[tokio::main]
async fn main() {
    let (a, b) = tokio::join!(task("A", 120), task("B", 80));
    println!("{a}\n{b}");
}
```

- `tokio::join!` drives several futures concurrently on the same task until all complete.
- `tokio::spawn` schedules an independent task that can run on another worker thread (requires `Send + 'static`).
- `tokio::select!` waits for the first future to finish and cancels the rest.

> Golden rule: never call `std::thread::sleep` or heavy blocking I/O inside an `async fn`. That stalls the executor's worker thread. Use `tokio::time::sleep` or offload blocking work with `tokio::task::spawn_blocking`.
