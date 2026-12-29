## A counter behind a reference

A cache lookup takes `&self`. We want to count hits without requiring every reader to hold exclusive access to the cache. A `Cell<u32>` field lets us replace the number through a shared reference. The rest of the structure still follows the usual borrowing rules.

`get()` gives you a copy for `Copy` types. `set` replaces the contents and `replace` also returns the previous value. Follow the number each call receives.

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

`reader` still points to the same cache. `previous` keeps the number 2 even after we reset the field. The diagram shows the field inside the structure.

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

Doesn't that break the promise of `&`? The promise is there to protect whoever holds a reference **into** the value: if someone keeps a `&` to the third item of a `Vec`, the `Vec` must not move. A `Cell` never hands out a reference into itself. It only copies the value out or swaps the whole value, and with nobody pointing at the contents there is nothing to become invalid.

What remains is the danger of two threads writing at the same time, and that one the compiler rejects: a `Cell` can't be shared between threads.

```rust,compile_fail,E0277
use std::cell::Cell;
use std::thread;

fn main() {
    let hits = Cell::new(0);
    thread::scope(|s| {
        s.spawn(|| hits.set(1));
    });
}
```

This permission to change a value through a `&` is called **interior mutability**. Under every type that offers it there is a single part, `UnsafeCell`, which tells the compiler not to assume that the contents stay put while a reference exists. Each type around it picks its own way of keeping the rule standing.

A `Cell<String>` can receive another string via `replace`. Calling `get` would require copying a `String`. Editing a string or vector in place while there are several owners calls for a reference into it, and for another tool.

## RefCell: the rule checked at run time

There are cases where the compiler can't prove that a borrow is safe, but you know it is. `RefCell<T>` moves the rule of one writer or many readers to the moment the program runs. `borrow()` borrows to read and `borrow_mut()` to write, even when the `RefCell` itself is immutable; if the rule is broken, you get a panic instead of a compile error:

```rust,should_panic
use std::cell::RefCell;

fn main() {
    let balance = RefCell::new(100);
    let reading = balance.borrow();
    *balance.borrow_mut() -= 30;
    println!("{reading}");
}
```

How does it know, at run time, whether someone is reading? It counts. Next to the value, a `RefCell` keeps a number: zero when nobody has borrowed anything, positive with the number of readers, and -1 when there is a writer. Every call looks at the number before answering. Build the program and watch the counter:

```figure refcell-flag
`RefCell` counts the live borrows and checks the rule on every call.
```

It is the same rule as in the chapter *References and borrowing*, with a number in place of a proof. The number has a price: a `RefCell<i32>` takes 16 bytes, against 4 for the `i32` alone, and each borrow is one more sum and one more comparison. A `Cell<i32>` has nothing to count and stays at 4 bytes.

## A guard controls the borrow

`borrow()` returns a guard called `Ref<T>`. It keeps the borrow active until it is dropped, and its `drop` is where the counter goes back. The same applies to the exclusive guard `RefMut<T>`. When in doubt, give the guard a short block or release it with `drop`. Copying out the number lets you keep using it.

When contention is expected, `try_borrow_mut()` returns `Err` if another reader or writer is active. A failed attempt leaves the value untouched.

```rust
use std::cell::RefCell;

fn main() {
    let balance = RefCell::new(100);
    let reading = balance.borrow();
    let before = *reading;
    assert!(balance.try_borrow_mut().is_err());
    drop(reading);
    *balance.borrow_mut() -= 30;
    println!("{before} {}", balance.borrow());
}
```

The guard that causes trouble is the one you don't see. A guard created in the middle of an expression, with no name, lives until the end of the statement. In the header of a `for`, the statement is the whole loop:

```rust,should_panic
use std::cell::RefCell;

struct Button {
    clicks: RefCell<Vec<u32>>,
}

impl Button {
    fn notify(&self) {
        for click in self.clicks.borrow().iter() {
            self.listener(*click);
        }
    }

    fn listener(&self, click: u32) {
        self.clicks.borrow_mut().push(click + 1);
    }
}

fn main() {
    let button = Button { clicks: RefCell::new(vec![1]) };
    button.notify();
}
```

`notify` is still reading the list when `listener` tries to write to it: *RefCell already borrowed*. Each function is right on its own, and the panic only shows up when one calls the other. The fix is to take out what you need **before** calling anyone: `let copy = self.clicks.borrow().clone();` on a line of its own, and the `for` walks the copy. The guard dies at the semicolon.

The name of the variable matters too. `let _ = balance.borrow_mut();` releases the guard right away, because `_` keeps nothing; `let _guard = balance.borrow_mut();` holds it until the end of the block.

## Several owners of one cart

An `Rc` only hands out `&T`, and a `RefCell` turns a `&` into permission to write. Together they give a value several owners who can change it, one at a time:

```rust
use std::cell::RefCell;
use std::rc::Rc;

fn main() {
    let cart = Rc::new(RefCell::new(Vec::new()));
    let anas = Rc::clone(&cart);
    let bens = Rc::clone(&cart);

    anas.borrow_mut().push("coffee");
    bens.borrow_mut().push("bread");

    println!("{:?}", cart.borrow());
}
```

Each `borrow_mut()` on those lines dies at the end of its own statement, which is why the two never meet. Use `RefCell` sparingly: every mistake it lets compile becomes a possible panic. When you can rearrange the code and let the compiler do the checking, that is better.

## Choosing a tool

All these types answer the same question, *who makes sure nobody reads while someone writes?*, and each answer tells you what happens when the rule is broken:

| Type | Who checks | If the rule is broken | Across threads |
|---|---|---|---|
| `&mut T` | the compiler | it doesn't compile | yes, one at a time |
| `Cell<T>` | nobody has to: it doesn't lend | it can't be broken | no |
| `RefCell<T>` | a counter, at run time | a panic, or `Err` with `try_` | no |
| `OnceCell<T>` | it takes a value only once | `set` returns `Err` | no |
| `Mutex<T>` | a lock, at run time | the other thread waits | yes |

- Start with `&mut T` if the signature can require exclusive access.
- Use `Cell` to replace a whole value. For a counter, read a copy, add and write back.
- Use `RefCell` to borrow the contents. Release the guard before a call that can reach the same object again.
- `Rc<RefCell<T>>` works within one thread. The next chapter introduces `Mutex` and the other tools for crossing that boundary.
