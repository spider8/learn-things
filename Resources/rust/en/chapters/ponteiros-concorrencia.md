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

`sum(rest)` gets a `&Box<List>` where the function asks for a `&List`, and it works: the compiler follows the pointer on its own when the types call for it, which is called *deref coercion*. It works for every type that implements the `Deref` trait, which says what value the pointer leads to: `Box`, `Rc`, `Vec` and `String` implement it. That is why a `&String` passes where a `&str` is expected.

A list like this is good for learning, and expensive if it is long. Dropping the first item drops the second, which drops the third, one call inside another: with 200 thousand items, this program overflows the stack when it ends, if compiled without optimizations. Anyone who needs a real list uses `Vec` or takes the links apart in a loop.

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

To drop a value earlier, use the `drop(value)` function, which takes ownership and lets the value go out of scope right there. You can't call the `drop` method itself directly, which prevents freeing the same thing twice.

The order of all this is defined, and sometimes it matters. The variables of a block go in the **reverse** order of their creation, because the last one may depend on the first ones. What is inside a value goes in **forward** order: the fields of a struct as they were declared, the items of a `Vec` from first to last.

```rust
# #![allow(dead_code)]
struct Part(&'static str);

impl Drop for Part {
    fn drop(&mut self) {
        println!("{} is gone", self.0);
    }
}

struct Car {
    engine: Part,
    wheels: Vec<Part>,
}

fn main() {
    let _car = Car { engine: Part("engine"), wheels: vec![Part("wheel 1"), Part("wheel 2")] };
    let _key = Part("key");
    println!("end of main");
}
```

`key`, created last, goes first, and then the car from the inside: `engine`, `wheel 1`, `wheel 2`. Two cases go before the end of the block. When you assign a new value to a variable, the old one is dropped on the spot. And `let _ = open();` doesn't keep what the function returned, so it dies right there; `let _x = open();`, on the other hand, creates an ordinary variable, which lives until the end. With a variable on the right, `let _ = value;` does nothing: it neither moves the value nor drops it.

None of this is only about memory. `drop` is where a file closes, a lock is released and a connection ends, and that is why the order counts: a file should close before its temporary folder is deleted.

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

The count lives on the heap, next to the value, and that is why any of the owners can find it. The block also has a second count, that of the **weak links**. `Rc::downgrade` creates a `Weak<T>`, which knows how to reach the value but doesn't own it: it doesn't keep it alive. To use the value through a `Weak`, call `upgrade()`, which returns a temporary `Rc`, or `None` if the value is already gone. Follow the two counts, with a `Playlist` that says so when it is dropped:

```figure rc-counts
Each `Rc` adds one to the count that lives next to the value; at zero, the value is dropped.
```

Sharing a value has one condition: nobody can change it. An `Rc` only hands out `&T`, because with several owners nothing guarantees that no one is reading.

```rust,compile_fail,E0596
use std::rc::Rc;

fn main() {
    let name = Rc::new(String::from("Favorites"));
    let anas = Rc::clone(&name);
    name.push('!');
    println!("{anas}");
}
```

`Rc` itself has two ways out. `Rc::get_mut` returns `Some(&mut T)` only when there is a single owner, and `Rc::make_mut` copies the value if there is more than one, and changes the copy. For several owners to change the **same** value you need another tool, the one in the next chapter.

## Weak and cycles

Imagine a folder that owns its children. If each child also holds an `Rc` pointing to the folder, parent and child keep each other alive even after the rest of the program no longer uses either of them. Rust allows the cycle. Both counts stay above zero and the memory stays allocated.

```figure rc-cycle
Swap the way back for `Weak` and see who gets dropped.
```

The folder should keep its children alive, and the way back uses `Weak`. That is a decision about who owns whom, and it comes before the code. To build this pair for real you would still have to change the list of a parent that is already inside an `Rc`, which the next chapter solves.

This program asks for a value before and after it is dropped. Predict both lines before running it.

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

Try keeping `let extra = link.upgrade();` before `drop(data)`. Print `extra` at the end. Why does the second lookup now work?

## Summary

- `Box` gives a recursive link a known size.
- Variables are dropped from last to first; fields and items, from first to last.
- `Rc::clone` shares the value, for reading only. Its last strong owner determines when it is dropped.
- `Weak` lets you follow a link that may have expired. Choose the direction of ownership before building a tree.
