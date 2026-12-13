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

A `Cell<String>` can receive another string via `replace`. Calling `get` would require copying a `String`. Editing a string or vector in place with multiple owners calls for another tool.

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

## A guard controls the borrow

`borrow()` returns a guard called `Ref<T>`. It keeps the borrow active until dropped. The same applies to the exclusive guard `RefMut<T>`. Give a guard a short block or drop it explicitly. Copying out the number lets you keep using it.

When contention is expected, `try_borrow_mut()` returns `Err` if another reader or writer is active. A failed attempt leaves the value untouched.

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

## Several owners of one cart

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

Use `RefCell` sparingly: every mistake it lets compile becomes a possible panic. When you can rearrange the code and let the compiler do the checking, that is better.

## Choosing a tool

- Start with `&mut T` if the signature can require exclusive access.
- Use `Cell` to replace a whole value. For a counter, read a copy, add and write back.
- Use `RefCell` to borrow the contents. Release the guard before a call that can reach the same object again.
- `Rc<RefCell<T>>` works within one thread. The next chapter covers crossing that boundary.
