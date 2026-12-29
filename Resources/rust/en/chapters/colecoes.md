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

Inside, a `Vec` is like a `String`: on the stack, a pointer, `len` and `cap`; on the heap, the items side by side. `cap` is the space already reserved. As long as there is room, a `push` just writes into the next free slot. When it runs out, the `Vec` asks for a bigger block, and usually that means copying every item over and giving back the old one, as the chapter *References and borrowing* showed:

```figure vec-growth
Press `push` and count: almost always cheap, now and then it copies everything.
```

The capacity doubles with each change: for an `i32`, it goes from 0 to 4, 8, 16, 32. Doubling is what keeps the bill low. By the time the list has n items, all the copies put together come to less than 2n, so each `push` costs a fixed amount of time on average, even if one of them, now and then, copies everything. A cost that does not depend on the size of the list is written O(1), and when it only holds as the average of many calls it is called *amortized*. A cost that grows along with the list is O(n).

The library guarantees that average, and not the number 2, which may change. If you already know how many items are coming, you can reserve the space up front with `Vec::with_capacity(9)`, and no item changes places.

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
println!("{} characters", word.chars().count());
for c in word.chars() {
    print!("[{c}]");
}
println!();
```

`chars()` goes over the characters, each one a `char`, which takes 1 to 4 bytes in the text and is almost always a whole letter; the chapter *Slices* showed the exceptions. `bytes()` goes over the bytes. To join text, there are three tools:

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

The last part is there for a reason: **the order of a `HashMap` is not defined**. Going over the same map twice in the same program gives the same order, but another run may give a different one. To show the result the same way every time, collect the pairs into a `Vec` and sort it. `Vec<_>` lets the compiler infer the item type, `(&&str, &u32)`, and `collect` gathers what `iter` goes over; both come back in the chapter *Closures and iterators*.

## How a HashMap finds the key

The idea is to turn the key into a place. A function, the *hash*, mixes the bytes of the key and returns a number, and the remainder of dividing it by the size of the table says where to store the pair. To search, the map does the sum again and goes straight to that place, without looking at the others. The figure uses a toy sum in place of the hash:

```figure hashmap-buckets
A sum over the key says where to look.
```

Two different keys can land in the same place, a **collision**. That is why the map stores the key along with the value and, once it gets to the place, still compares with `==`. Hence the two requirements on the type of the key, the `Hash` and `Eq` traits. An `f64` has neither, because `NaN` is not even equal to itself. Declaring the map still compiles; the error comes at the first call that needs the key:

```rust,compile_fail,E0599
use std::collections::HashMap;

let mut prices: HashMap<f64, i32> = HashMap::new();
prices.insert(1.5, 3);
```

rustc says that `insert` exists, *but its trait bounds were not satisfied*, and lists what was missing: `f64: Eq` and `f64: Hash`. It is E0599, the same as for a method that does not exist, because `insert` only exists for keys that have both traits. Without the type written in the declaration, or with `HashMap::from([(1.5, 3)])`, the same gap shows up as E0277, *the trait bound `{float}: Eq` is not satisfied*. The fix is another key: the price in cents, as an integer, will do.

With few keys per place, finding one costs the same in a map of ten pairs and in one of a million: O(1) on average. In the worst case, with all of them in the same place, the search becomes that of a list, O(n). To keep that from happening, the map grows when it fills up, and the keys spread out again, because the division is now by another number. That is why the order of a map means nothing.

Rust's hash, SipHash 1-3, is slower than one built only for speed, and there is a reason. It mixes in numbers that change from one map to another, so nobody can send your server a list of keys that all land in the same place. The real table is also smarter than the one in the figure: it is a port of Google's SwissTable, where a pair that collides goes to another free place, and not to a list.

## Which collection to use

| Collection | Cheap | Expensive | Order |
|---|---|---|---|
| `Vec` | reading by index and adding or removing at the end, O(1) | adding or removing at the start or in the middle, O(n) | order of arrival |
| `VecDeque` | adding or removing at both ends, O(1) | adding or removing in the middle, O(n) | order of arrival |
| `HashMap` | finding, adding and removing by key, O(1) on average | going through it in order: only by sorting separately | none |
| `BTreeMap` | finding, adding and removing by key, O(log n), and going through it in order | a little slower than `HashMap` on each lookup | order of the keys |

When in doubt, start with `Vec`. The common mistake with it is removing several items one by one: each `remove(i)` shifts everything after it by one place, and in a loop that gives O(n²), a million steps for a thousand items. `retain`, which takes the condition for an item to stay, does the same in a single pass.

## Summary

- `Vec<T>`: a list that grows. Index for what must exist, `get` for what may be missing.
- `for x in &v` reads, `for x in &mut v` changes with `*x`, `for x in v` consumes.
- `String`: UTF-8 in bytes. `len` counts bytes, `chars` goes over characters, `format!` joins without moving.
- `HashMap<K, V>`: value by key, `get` returns `Option`, `entry(...).or_insert(...)` to count and accumulate. The key needs `Hash` and `Eq`, and the order is not defined.
