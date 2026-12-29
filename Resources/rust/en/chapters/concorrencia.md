## Threads

A **thread** runs a piece of the program at the same time as the rest. `thread::spawn` takes a closure and runs it on a new thread; `join` waits for it to finish and returns a `Result` with the closure’s value or the thread’s panic:

```rust
use std::thread;

fn main() {
    let numbers = vec![1, 2, 3, 4];
    let sum = thread::spawn(move || numbers.iter().sum::<i32>());
    println!("computing at the same time");
    println!("sum: {}", sum.join().unwrap());
}
```

The `move` is not decoration. The new thread may keep running after the function that created it has finished, so a reference borrowed from that function's stack could be left dangling. Without `move`, the closure would only borrow `numbers`, and the compiler refuses it:

```rust,compile_fail,E0373
use std::thread;

fn main() {
    let numbers = vec![1, 2, 3, 4];
    let sum = thread::spawn(|| numbers.iter().sum::<i32>());
    println!("sum: {}", sum.join().unwrap());
}
```

The requirement is general: what goes into a `spawn` can't hold anything borrowed with a deadline. It shows up in the signature as `'static`, and it explains the next error beginners run into. A slice received as a parameter is a borrow too, and `move` would only move the reference:

```rust,compile_fail,E0521
use std::thread;

fn sum(numbers: &[i32]) -> i32 {
    let t = thread::spawn(move || numbers.iter().sum::<i32>());
    t.join().unwrap()
}

fn main() {
    println!("{}", sum(&[1, 2, 3]));
}
```

The `join` is right there, but the signature of `spawn` doesn't know about it. To borrow, you need the tool in the next section.

The order in which different threads print is not guaranteed: two runs of the same program may interleave the lines differently.

In the first example, `move` gives the vector to the closure. The diagram shows both execution contexts. The four numbers stay in the same allocation during the transfer.

```memoria
--- Before spawn
main
  numbers: -> v  Vec
heap
  v: [1 2 3 4]
--- During the sum
main
  numbers: moved
  sum: JoinHandle
worker
  numbers: -> v  Vec
heap
  v: [1 2 3 4]
```

## Borrowing with a deadline

Sometimes you want to read a list in parallel and keep it afterwards. `thread::scope` ensures that its scoped threads finish before it returns. That lets them borrow data that outlives the scope. Save both handles before waiting for the first result.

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

## Messages between threads

One way for threads to work together is to send values to each other through a **channel**. `mpsc::channel()` returns both ends: the sender (`tx`) and the receiver (`rx`). The name says how many fit on each side: *multiple producer, single consumer*. That is why `tx` can be cloned and `rx` can't. Sending a value moves its ownership to the other side:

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

    let mut received: Vec<i32> = rx.iter().collect();
    received.sort();
    println!("{received:?}");
}
```

Each thread gets a clone of `tx`. `rx.iter()` yields each message and ends when every `tx` has been dropped; that is why the original is passed to `drop(tx)`. The order of arrival varies, and the `sort` keeps the output the same every time. Follow one possible order, and then take the `drop(tx)` away:

```figure channel-queue
`iter` ends when nobody is left who could send.
```

This channel's queue has no limit. If the producer is faster than the consumer, it grows until memory runs out. `mpsc::sync_channel(2)` creates a queue with two places, and the third `send` waits until someone takes an item.

## Shared state: Arc and Mutex

The other way is for several threads to use the same value. Two pieces make that safe:

- `Mutex<T>` lets one thread at a time touch the value. `lock()` waits for its turn and returns exclusive access, which releases the lock when it goes out of scope. The `unwrap` after it covers a single case: if a thread panicked while holding the lock, the `Mutex` becomes *poisoned* and `lock()` returns `Err`.
- `Arc<T>` is `Rc` for threads: the owner count uses atomic operations, which don't get mixed up when two threads count at the same time.

```rust
use std::sync::{Arc, Mutex};
use std::thread;

fn main() {
    let counter = Arc::new(Mutex::new(0));
    let mut threads = Vec::new();

    for _ in 0..8 {
        let counter = Arc::clone(&counter);
        threads.push(thread::spawn(move || {
            for _ in 0..1000 {
                *counter.lock().unwrap() += 1;
            }
        }));
    }
    for t in threads {
        t.join().unwrap();
    }
    println!("{}", *counter.lock().unwrap());
}
```

The result is always 8000. To see what the lock prevents, split `+= 1` into what it is: read the number, add one, write it back. You decide which thread moves, so try to lose a sum:

```figure lost-update
Adding one takes three steps: read, add, write. Without a lock, another thread can get in between.
```

This really happens. With 8 threads adding 100 thousand times each, reading and writing in separate operations, one run gave 161,733 instead of 800,000, and each run gives another number. In Rust, the shortest path to this mistake doesn't compile. An `Arc` alone, like `Rc`, only hands out `&T`:

```rust,compile_fail,E0594
use std::sync::Arc;
use std::thread;

fn main() {
    let counter = Arc::new(0);
    let mut c = Arc::clone(&counter);
    thread::spawn(move || {
        *c += 1;
    })
    .join()
    .unwrap();
    println!("{counter}");
}
```

A lock has a danger of its own. Whoever holds it while waiting for something else may be waiting for exactly the one that is waiting for it. With two locks, all it takes is two threads taking them in different orders. This is a *deadlock*:

```figure deadlock-two-locks
Two locks taken in opposite orders: each waits for the other. In the same order, they don't.
```

`join` counts too: release the guard before waiting for another thread, which may need that lock to finish. And keep the guard in a variable with a name, because `let _ = m.lock();` would release it on the same line. The compiler treats that case as an error.

## Other pieces

`Mutex` solves almost everything, and sometimes there is a better fit:

| Piece | When to use it |
|---|---|
| `AtomicU32` and its relatives | a single number: `n.fetch_add(1, Ordering::Relaxed)` reads, adds and writes in one indivisible step, with no lock |
| `RwLock<T>` | lots of reading and little writing: many read together, and a writer is alone |
| `Condvar` | waiting for a condition without asking over and over: the thread sleeps until another one wakes it |
| `LazyLock<T>` | a global value built on first use, only once, even if several threads arrive together |

The counter from the previous section would be better off with the first one:

```rust
use std::sync::atomic::{AtomicU32, Ordering};
use std::thread;

fn main() {
    let counter = AtomicU32::new(0);
    thread::scope(|s| {
        for _ in 0..8 {
            s.spawn(|| {
                for _ in 0..1000 {
                    counter.fetch_add(1, Ordering::Relaxed);
                }
            });
        }
    });
    println!("{}", counter.into_inner());
}
```

To split a large list among the cores of the machine, projects usually turn to the Rayon crate, which replaces `iter()` with `par_iter()` and takes care of the threads.

When you test concurrent code, check the results after joining or after the channel closes. A fixed delay doesn't guarantee that anyone has finished.

## Send and Sync

The compiler knows what can go to another thread through two traits that it implements on its own. `Send`: ownership of the value can pass to another thread. `Sync`: several threads can hold a reference to it at the same time. The two are a single idea, because `T` is `Sync` exactly when `&T` is `Send`.

A struct is `Send` if all of its fields are, and the same goes for `Sync`. That is why almost everything is both, and what matters are the exceptions:

| Type | `Send` | `Sync` | Why |
|---|---|---|---|
| `i32`, `String`, `Vec<i32>` | yes | yes | nobody can change them through a `&` |
| `Rc<T>` | no | no | the count is a plain sum, which two threads would lose |
| `Cell<T>`, `RefCell<T>` | yes | no | they change through a `&`, with no lock |
| `Arc<T>` | if `T` is both | if `T` is both | it counts without losing track, but doesn't protect the value |
| `Mutex<T>` | if `T` is `Send` | if `T` is `Send` | one thread at a time |
| `MutexGuard<T>` | no | if `T` is `Sync` | whoever locked is the one who unlocks |

The `Arc` row explains why `Arc<RefCell<T>>` won't do and `Arc<Mutex<T>>` will. An `Rc` is neither, and trying to send one to a thread is a compile error:

```rust,compile_fail,E0277
use std::rc::Rc;
use std::thread;

fn main() {
    let data = Rc::new(5);
    let other = Rc::clone(&data);
    thread::spawn(move || println!("{other}")).join().unwrap();
}
```

This is what is called *fearless concurrency*: two writes at the same time, or data freed while another thread is using it, become compile errors. What the compiler can't see is the logic: a deadlock, or a result that depends on which thread got there first, is still your problem.

## Summary

- `thread::spawn(move || …)` runs on a new thread; `join` waits for the result. To borrow, use `thread::scope`.
- Channels (`mpsc`) send values between threads; `Arc<Mutex<T>>` shares a value that all of them can change, one at a time.
- Adding without a lock loses counts; locks taken in different orders can leave everyone stuck.
- `Send` and `Sync` let the compiler refuse what is not safe across threads.
