## Collections that grow

Arrays have a fixed size, decided at compile time. The standard library's collections keep their items on the heap and grow while the program runs. This chapter covers the three that show up in almost every program: `Vec`, for a list of items; `String`, which you have seen a lot but still has details to cover; and `HashMap`, for finding a value by its key.

## Vec

A `Vec<T>` is a list of items of the same type `T`. You create it empty, with `Vec::new()`, or with items already in it, with the `vec!` macro:

```rust
let mut tasks: Vec<String> = Vec::new();
tasks.push(String::from("wash the dishes"));
tasks.push(String::from("water the plants"));

let mut grades = vec![7, 9, 4];
grades.push(10);
println!("{} tasks, {} grades: {grades:?}", tasks.len(), grades.len());
```

The annotation on `tasks` states the type, but here the compiler would infer it from the `push` calls. It is only required when nothing in the rest of the code says what the empty `Vec` will hold. With `vec![7, 9, 4]`, the compiler infers `Vec<i32>`.

Inside, a `Vec` is like a `String`: on the stack, a pointer, `len` and `cap`; on the heap, the items side by side. `cap` is the space already reserved. As long as `len` does not go past it, a `push` just writes into the next free slot. When it does, the `Vec` reserves a bigger block, copies the items over and gives back the old one, as the borrowing chapter showed. If you already know how many items are coming, you can reserve the space up front with `Vec::with_capacity(4)`. In the diagram, `_` is a slot that is reserved but still empty:

```memoria
--- `Vec::with_capacity(4)` after three `push` calls
main
  grades: -> a  len 3, cap 4
heap
  a: [7 9 4 _]
--- after the fourth `push`: it fit in the reserved space
main
  grades: -> a  len 4, cap 4
heap
  a: [7 9 4 10]
```

## Reading an item from a Vec

There are two ways, and the difference matters:

```rust
let grades = vec![7, 9, 4];
let second = grades[1];          // 9
let maybe = grades.get(1);       // Some(9)
let outside = grades.get(10);    // None
println!("{second} {maybe:?} {outside:?}");
```

`grades[10]` panics, just like with an array. `get` returns an `Option`, and the case where the item does not exist becomes a `None` for you to handle. Use the index when an item out of place would be a bug in the program, and `get` when the position comes from outside and may really not exist.

## Iterating over a Vec

A `for` loop goes over a `Vec` in three ways, depending on what you do with the items:

```rust
let mut prices = vec![10, 25, 40];

for p in &prices {          // only reads: p is &i32
    print!("{p} ");
}
println!();

for p in &mut prices {      // changes: p is &mut i32
    *p += 5;
}
println!("{prices:?}");

for p in prices {           // consumes: p is i32, and prices is no longer valid
    print!("{p} ");
}
println!();
```

`*p` is the *dereference*: `p` is a reference, and `*p` is the value it points to. When reading, Rust usually inserts the `*` for you; to assign through a `&mut`, you have to write it.

A `Vec` holds items of a single type. For a list that mixes kinds, use an enum with one variant per kind: a `Vec<Payment>` holds cash, bank transfer and card payments together.

## Inside a String

A `String` is a `Vec<u8>` with a promise: the bytes form valid UTF-8. That is why its length is in bytes, and an accented letter takes more than one:

```rust,playground
let word = String::from("café");
println!("{} bytes", word.len());
println!("{} letters", word.chars().count());
for c in word.chars() {
    print!("[{c}]");
}
println!();
```

`chars()` goes over the characters, each one a `char`, which takes 1 to 4 bytes in the text. `bytes()` goes over the bytes. To join text, there are three tools:

```rust
let mut greeting = String::from("good");
greeting.push_str(" morning");      // appends a &str
greeting.push('!');                 // appends a char

let name = String::from("Ana");
let sentence = greeting + ", " + &name;  // greeting is moved into sentence
println!("{sentence}");

let other = format!("{name} arrived at {}", 9);  // moves nothing
println!("{other}");
```

`+` takes ownership of the `String` on the left and appends a `&str` from the right, which is why you write `&name`. After it, `greeting` is no longer valid. To join several pieces without thinking about what gets moved, `format!` is clearer.

## HashMap

A `HashMap<K, V>` stores pairs of key and value and finds the value for a key without going through everything. It is not in the *prelude*, the set of names every Rust file sees without asking, so it needs a `use`:

```rust
use std::collections::HashMap;

fn main() {
    let mut stock: HashMap<String, u32> = HashMap::new();
    stock.insert(String::from("banana"), 12);
    stock.insert(String::from("apple"), 5);
    stock.insert(String::from("banana"), 20);   // replaces the 12

    match stock.get("banana") {
        Some(qty) => println!("bananas: {qty}"),
        None => println!("no bananas"),
    }
    println!("{:?}", stock.get("grape"));
    println!("{} products", stock.len());
}
```

`get` returns `Option<&V>`, because the key may not be there. Notice that you can look up a `String` key with a `&str`: `get("banana")`.

The most common case is updating a value that may not exist yet, as when counting occurrences. The `entry` method returns the key's slot, and `or_insert` puts in a starting value if the slot is empty, returning a `&mut` to the value:

```rust
use std::collections::HashMap;

fn main() {
    let text = "the cat sat on the mat and the cat ran";
    let mut counts: HashMap<&str, u32> = HashMap::new();
    for word in text.split_whitespace() {
        *counts.entry(word).or_insert(0) += 1;
    }
    let mut pairs: Vec<_> = counts.iter().collect();
    pairs.sort();
    println!("{pairs:?}");
}
```

The last part is there for a reason: **the order of a `HashMap` is not defined**. Going over the same map twice in the same program gives the same order, but another run may give a different one. To show the result the same way every time, collect the pairs into a `Vec` and sort it. `Vec<_>` lets the compiler infer the item type, `(&&str, &u32)`, and `collect` gathers what `iter` goes over; both come back in the iterators chapter.

## Summary

- `Vec<T>`: a list that grows. Index for what must exist, `get` for what may be missing.
- `for x in &v` reads, `for x in &mut v` changes with `*x`, `for x in v` consumes.
- `String`: UTF-8 in bytes. `len` counts bytes, `chars` goes over letters, `format!` joins without moving.
- `HashMap<K, V>`: value by key, `get` returns `Option`, `entry(...).or_insert(...)` to count and accumulate. No defined order.
