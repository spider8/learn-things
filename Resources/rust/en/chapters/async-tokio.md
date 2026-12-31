## Waiting without tying up a thread

A chat server with ten thousand people connected spends nearly all its time doing nothing: each connection is waiting for someone to type. With what you have seen so far, each wait takes up a thread. A thread created by `std::thread` reserves 2 MiB of stack by default, so ten thousand of them reserve 20 GB of addresses; and for every message the operating system has to stop one thread and resume another.

With `async`, what waits is a value of a few dozen or a few hundred bytes, called a *future*, and a single thread looks after thousands of them: while one waits, the thread moves another one along. The price is that the function is no longer an ordinary call, and something in the program has to tell each future when to go on.

This solves **waiting**, not computing. Compressing a video or adding up a billion numbers keeps the processor busy from start to finish, and what helps there is the threads from the chapter *Threads and communication*.

## What `async fn` actually does

Calling an `async fn` does **not** run its body. The call returns right away with a value that implements the `std::future::Future` trait, and the body only moves when someone calls that value's `poll` method. Each `poll` runs until the body finishes or until it has to wait for something, and says which of the two happened.

To see this without a network or a clock, this program has a `Pause`, a future that asks to wait on the first poll and is ready on the second. `main` plays the part of whoever polls:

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
    println!("starts with {n}");
    Pause(false).await;
    println!("resumes with {n}");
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

`Poll::Pending` means "not yet", and `Poll::Ready(6)` carries the result. Why does the second poll carry on from the middle of the function, with `n` still at 3, when `main` ran other lines in between? Walk through the program and watch the stack and `fut`:

```figure async-state-machine
An `async fn` becomes a value that remembers where it stopped and what it still needs.
```

The compiler turns the function into a **state machine**: an enum with one variant for each place where it can be stopped, and in each variant only the variables that will still be used from there on. The stack frame exists while `poll` is running and is gone when it returns. Whatever has to cross an `.await` lives inside the future.

That gives you a sum worth doing: a future is as big as the largest of those variants. Change what crosses the pause:

```figure future-size
What will still be used after the `.await` takes up room inside the future. The bar is to scale.
```

## What `.await` does

A future can wait for another one, and that is what `.await` is for. Inside an `async fn`, `double(a).await` is a hidden loop: it polls the inner future; if the answer is `Ready(v)`, the expression is worth `v` and the body goes on; if it is `Pending`, the outer function also returns `Pending` to whoever polled it. That "not yet" climbs from future to future up to whoever started it all, and the thread is free without any function along the way having to know why.

What starts it all is the **executor**, the loop that calls `poll` on the outermost future. The standard library defines the `Future` trait and the syntax, and leaves the executor to you or to a library such as **Tokio**. One of a few lines is enough to run simple futures:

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

This executor is a busy-polling demonstration: it calls `poll` nonstop until the future is ready, keeping the CPU busy while it waits. `Waker::noop()` notifies no one, so the loop has nothing to wait for either.

## Inside `Poll::Pending` and `Poll::Ready`

Each call to `poll` returns one of two answers, and each is a promise:

- `Poll::Ready(value)`: it's over, here is the result. The future must not be polled again.
- `Poll::Pending`: not yet, **and I'll let you know when it is worth asking again**. The notice is the `Waker` that comes inside the `Context`: before answering `Pending`, the future hands it to whoever will know that the wait is over, or, if it can already go on, fires it on the spot with `wake_by_ref()`.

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

A real executor trusts that notice. After a `Pending` it takes the task out of the queue and, with the queue empty, puts its own thread to sleep. When the `Waker` fires, the task goes back into the queue and only then is polled. Compare it with the executor above:

```figure executor-and-waker
Whoever returns `Pending` has to make sure someone calls `wake`.
```

That is why the [`Future::poll` documentation](https://doc.rust-lang.org/std/future/trait.Future.html#tymethod.poll) requires a pending future to arrange for the notice. A future that answers `Pending` and forgets about it works in the executor that polls nonstop and hangs forever in a real one.

The `Pin` in the signature answers a problem. Between one `.await` and the next, the future of an `async fn` keeps its local variables inside itself, and one of them may be a reference to another. If the future were moved after it started, that reference would point to the old address. `Pin<&mut F>` is the guarantee that the value won't leave its place anymore, and that is why `poll` only accepts a future like that. `pin!` pins the future on the stack; `Box::pin`, on the heap. Types with no reference to themselves, like `Countdown`, are `Unpin`: for them `Pin` restricts nothing, and `self.0 -= 1` compiles.

## Async concurrency with Tokio

For networking, timers and thousands of concurrent tasks in production, the ecosystem uses **Tokio**. It is a crate, which does not come with Rust, and that is why the example below has no **Run** here. To run it, copy it to the Playground, choose **Cargo** instead of **rustc** and, in the `Cargo.toml` tab, put `tokio = { version = "1", features = ["full"] }` under the `[dependencies]` line. The first time, Cargo downloads the crate, and needs a connection; without the dependency, the compiler answers E0433, *cannot find module or crate `tokio`*, and also E0752, *`main` function is not allowed to be `async`*, because it is `#[tokio::main]` that turns this `main` into an ordinary one:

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

The two tasks finish in 120 ms, not 200. What makes the waits run together is someone polling both futures, and it is easy to write code that looks like it does that and doesn't. Change the way of waiting and the times:

```figure join-timeline
Only `join!` and `spawn` make two waits run at the same time.
```

- `tokio::join!` polls several futures within the same task and waits for all of them to finish.
- `tokio::spawn` creates an independent task, which may continue on another thread of the pool. That is why it requires `Send + 'static`: the whole future, with everything that crosses an `.await`, has to be able to change threads.
- `tokio::select!` waits for the first future to be ready and **cancels** the rest.

Canceling a future is just dropping it: it stops at the `.await` where it was, the variables it held go through `drop`, and the rest of the body never runs. What it already did stays done. A task that writes the header, waits and writes the content can be canceled halfway and leave only the header in the file.

## The lock that crosses an `.await`

The `Send` requirement shows up early, and nearly always for the same reason: a `std::sync::Mutex` guard that is alive during an `.await`. The guard has to be released on the thread that took it, so it is not `Send`, and neither is the future that keeps it inside. This `schedule` asks for the same things as `tokio::spawn`:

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

The error, *future cannot be sent between threads safely*, points at the `.await` and at the guard alive across it. The compiler looks at the block where the variable was declared, and a `drop(total)` before the pause doesn't convince it: put the two lines of the lock in a block of their own, one that ends before the `.await`. That also avoids a defect the compiler doesn't see, holding the lock for the whole wait while the other tasks queue at the door.

> Golden rule: never call `std::thread::sleep` or heavy blocking I/O inside an `async fn`. That stalls the executor's whole thread, and with it every task that was in the queue. Use `tokio::time::sleep` or move the blocking work to `tokio::task::spawn_blocking`.
