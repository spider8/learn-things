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

One way for threads to work together is to send values to each other through a **channel**. `mpsc::channel()` returns both ends: the sender (`tx`) and the receiver (`rx`). Sending a value moves its ownership to the other side:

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

Each thread gets a clone of `tx`. `rx.iter()` yields each message and ends when every `tx` has been dropped; that is why the original is passed to `drop(tx)`. The order of arrival varies, and the `sort` keeps the output the same every time.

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

The result is always 8000. Without the `Mutex`, two threads could read the same value, add one and write the same result, and counts would be lost. In Rust, this program without a lock doesn't even compile.

Imagine two threads from this example with one increment each. A holds the lock in this snapshot. B may already have its own `Arc` but can only access the number once A releases the guard.

```memoria
main
  counter: -> m  Arc
worker A
  counter: -> m  Arc + guard
worker B
  counter: -> m  Arc
heap
  m: Mutex(1)
```

Release the guard before waiting for another thread with `join`. If it needs the same lock to finish, both threads will wait forever. This is a *deadlock*. Check results after joining or closing the channel. A fixed delay cannot guarantee completion.

## Send and Sync

The compiler knows what can go to another thread through two traits that it implements on its own: `Send` (ownership can pass to another thread) and `Sync` (a reference can be shared between threads). An `Rc` is neither, because its count is not atomic, and trying to send one to a thread is a compile error:

```rust,compile_fail,E0277
use std::rc::Rc;
use std::thread;

fn main() {
    let data = Rc::new(5);
    let other = Rc::clone(&data);
    thread::spawn(move || println!("{other}")).join().unwrap();
}
```

A `RefCell` sits halfway: it can move to another thread, but it can't be shared, because its check isn't atomic either. Across threads, `Mutex` plays its role.

This is what is called *fearless concurrency*: two writes at the same time, or data freed while another thread is using it, become compile errors. What the compiler can't see is the logic: a deadlock, or a result that depends on which thread got there first, is still your problem.

## Summary

- `thread::spawn(move || …)` runs on a new thread; `join` waits for the result.
- Channels (`mpsc`) send values between threads; `Arc<Mutex<T>>` shares a value that all of them can change, one at a time.
- `Send` and `Sync` let the compiler refuse what is not safe across threads.
