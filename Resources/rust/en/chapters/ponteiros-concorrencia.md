## Pointers that own

Who releases a value when it is no longer needed? A reference borrows a value. A `Box<T>` takes ownership and an `Rc<T>` lets several owners share it. Follow what happens when the last owner goes away.

## Box: a value on the heap

`Box<T>` stores a value on the heap and leaves only the pointer on the stack:

```rust
fn main() {
    let b = Box::new(5);
    println!("{}", *b + 1);
}
```

`*b` follows the pointer to the value, as with a reference. There is no reason to put an `i32` on the heap; `Box` is for three situations: a large value you want to move without copying its bytes, a value whose type is only known by the trait it implements (`Box<dyn Trait>`), and a type that contains itself.

The last one is the one that requires `Box`. A linked list is an item followed by another list, or the end:

```rust,compile_fail,E0072
enum List {
    Item(i32, List),
    End,
}

fn main() {}
```

To set aside space for a `List`, the compiler needs its size, which includes the size of a `List`, which includes the size of a `List`… The size would be infinite. A `Box<List>` always has the size of a pointer, and the recursion moves to the heap:

```rust
enum List {
    Item(i32, Box<List>),
    End,
}

use List::{End, Item};

fn sum(list: &List) -> i32 {
    match list {
        Item(value, rest) => value + sum(rest),
        End => 0,
    }
}

fn main() {
    let list = Item(1, Box::new(Item(2, Box::new(Item(3, Box::new(End))))));
    println!("{}", sum(&list));
}
```

In memory, only the first `Item` is on the stack. Each `Box` holds the address of the next item on the heap, drawn right below it:

```memoria
main
  list: -> a  Item(1, Box)
heap
  a: Item(2, Box ↓)
  b: Item(3, Box ↓)
  c: End
```

`sum(rest)` gets a `&Box<List>` where the function asks for a `&List`, and it works: the compiler follows the pointer on its own when the types call for it, which is called *deref coercion*. It is the same mechanism that lets you pass a `&String` where a `&str` is expected.

## Drop: what happens at the end

When an owner goes out of scope, Rust calls the value's `drop`, and that is where `Box`, `String` and `Vec` give their memory back. A type of your own can do something at that moment by implementing the `Drop` trait:

```rust
struct File {
    name: &'static str,
}

impl Drop for File {
    fn drop(&mut self) {
        println!("closing {}", self.name);
    }
}

fn main() {
    let _a = File { name: "a.txt" };
    let b = File { name: "b.txt" };
    println!("working");
    drop(b);
    println!("b is gone");
}
```

Variables are dropped in the reverse order of their creation, at the end of the block. To drop a value earlier, use the `drop(value)` function, which takes ownership and lets the value go out of scope right there. You can't call the `drop` method itself directly, which prevents freeing the same thing twice.

## Rc: more than one owner

Sometimes a value has no obvious owner: several parts of the program use it, and it should live as long as any of them needs it. `Rc<T>` (*reference counted*) counts the owners. `Rc::clone` does not copy the value: it creates one more owner and adds one to the count. When the last owner goes out of scope, the value is freed.

```rust
use std::rc::Rc;

struct Playlist {
    name: String,
}

fn main() {
    let favorites = Rc::new(Playlist { name: String::from("Favorites") });
    let anas = Rc::clone(&favorites);
    println!("{} has {} owners", anas.name, Rc::strong_count(&favorites));
    {
        let bens = Rc::clone(&favorites);
        println!("now {}", Rc::strong_count(&bens));
    }
    println!("back to {}", Rc::strong_count(&favorites));
}
```

Writing `Rc::clone(&x)` instead of `x.clone()` is a convention: it makes clear that only the count changes, not that an expensive copy is made.

Inside the block, three variables reach the same playlist. The diagram omits the name buffer to focus on the owner count.

```memoria
--- Inside the block
main
  favorites: -> p
  anas: -> p
  bens: -> p
heap
  p: Playlist · 3 Rc
--- After the block
main
  favorites: -> p
  anas: -> p
heap
  p: Playlist · 2 Rc
```

## Weak and cycles

Imagine a folder that owns its children. If each child also holds an `Rc` pointing to the folder, parent and child keep each other alive even after the rest of the program no longer uses either of them. Rust allows the cycle. Both counts stay above zero and the memory stays allocated.

The folder should keep its children alive. The way back can use `Weak<T>`. `Rc::downgrade` creates this link without adding a strong owner. `upgrade()` tries to obtain a temporary `Rc` and returns `None` if the value has already been dropped. Predict both lines before running this.

```rust,playground
use std::rc::{Rc, Weak};

fn main() {
    let data = Rc::new(42);
    let link: Weak<i32> = Rc::downgrade(&data);
    println!("{:?}", link.upgrade());
    drop(data);
    println!("{:?}", link.upgrade());
}
```

The first `println!` prints `Some(42)`. Its temporary `Rc` goes away at the end of that statement. After `drop(data)` the value has been dropped. The weak link keeps the allocation around with the metadata needed to detect this state.

```memoria
--- Rc::downgrade
main
  data: -> a  Rc
  link: -> a  Weak
heap
  a: 42 · 1 Rc · 1 Weak
--- drop(data): the value was dropped
main
  data: moved
  link: -> a  Weak
heap
  a: 0 Rc · 1 Weak
```

Try keeping `let extra = link.upgrade();` before `drop(data)`. Print `extra` at the end. Why does the second lookup now work?

## Summary

- `Box` gives a recursive link a known size.
- `Rc::clone` shares the value. Its last strong owner determines when it is dropped.
- `Weak` lets you follow a link that may have expired. Choose the direction of ownership before building a tree.
