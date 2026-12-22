## Functions written in place

A **closure** is a function without a name, written where it is going to be used. The parameters go between vertical bars, and the body comes after them:

```rust
fn main() {
    let double = |x: i32| x * 2;
    let add = |a: i32, b: i32| -> i32 {
        let total = a + b;
        total
    };
    println!("{} {}", double(21), add(2, 3));
}
```

You can leave the types out: the compiler infers them from the first use. You have already seen closures in `map`, `find` and `map_err`, where the caller hands a piece of behavior to the function it calls.

What sets a closure apart from an ordinary function is that it **sees the variables around the place where it was written**, and can use them in its body:

```rust
fn main() {
    let limit = 10;
    let above = |x: i32| x > limit;
    println!("{} {}", above(3), above(15));
}
```

An `fn` inside `main` could not read `limit`. The closure *captures* the variable.

## How a closure captures

It captures in the lightest way its body allows, with the same borrowing rules as always:

- if it only reads, it takes a `&` reference;
- if it changes something, it takes a `&mut`, and the closure itself has to be `let mut`, because calling it changes something;
- if it consumes the value (moves it somewhere else), it takes ownership.

```rust
fn main() {
    let mut clicks = 0;
    let mut click = || clicks += 1;
    click();
    click();
    println!("{clicks} clicks");
}
```

As long as `click` exists and is still going to be used, it holds the `&mut` to `clicks`. Reading `clicks` in the middle of that is the E0502 from the borrowing chapter:

```rust,compile_fail,E0502
fn main() {
    let mut clicks = 0;
    let mut click = || clicks += 1;
    println!("{clicks} clicks");
    click();
}
```

The keyword `move` before the bars makes the closure take ownership of everything it uses, even if it only reads it. You use it when the closure is going to outlive the function that created it, as in the chapter on threads. A `Copy` value is copied in: with `move`, a `clicks += 1` would change the closure's copy, and the `clicks` outside would stay at 0.

## Closures as parameters

To take a closure, a function says what kind of call it accepts, with one of these three traits:

- `Fn`: can be called many times and doesn't change what it captured;
- `FnMut`: can be called many times and changes what it captured;
- `FnOnce`: can be called at least once, even if it consumes what it captured.

Each one also accepts the ones before it: asking for `FnOnce` takes any closure, and asking for `Fn` takes only those that change and consume nothing. When you write a function, ask for the least it needs: if it calls the closure just once, `FnOnce`.

```rust,playground
fn apply_twice(f: impl Fn(i32) -> i32, x: i32) -> i32 {
    f(f(x))
}

fn main() {
    let add_ten = |n| n + 10;
    println!("{}", apply_twice(add_ten, 1));
    println!("{}", apply_twice(|n| n * n, 3));
}
```

The standard library uses this everywhere. `sort_by_key` sorts by a key that you compute:

```rust
fn main() {
    let mut names = vec!["Charlotte", "Bea", "Kai", "Ana Maria"];
    names.sort_by_key(|name| name.len());
    println!("{names:?}");
}
```

## Iterators

An **iterator** hands out a sequence of items, one at a time. There is one behind every `for`. It is any type that implements the `Iterator` trait, which has one required method:

```rust,ignore
trait Iterator {
    type Item;
    fn next(&mut self) -> Option<Self::Item>;
}
```

Each `next` returns `Some(item)` until the sequence runs out, and then `None`. `type Item` is the type of the items, which each iterator defines:

```rust
fn main() {
    let grades = vec![7, 9];
    let mut it = grades.iter();
    println!("{:?}", it.next());
    println!("{:?}", it.next());
    println!("{:?}", it.next());
}
```

A `Vec` gives you three iterators, which match the three kinds of `for` from the collections chapter: `iter()` yields `&T`, `iter_mut()` yields `&mut T`, and `into_iter()` consumes the `Vec` and yields each `T`.

## Adapters and consumers

The methods of `Iterator` fall into two groups. **Adapters** turn one iterator into another: `map` changes each item, `filter` lets only some through, `enumerate` pairs each item with its position, `rev` reverses, `take(n)` stops after `n`, `skip(n)` skips `n`, `zip` walks alongside another iterator. **Consumers** ask for the items and give you a result. `sum`, `count`, `max`, `min` and `collect` (which gathers the items into a collection) go all the way to the end; `find`, `any` and `all` stop as soon as they know the answer.

```rust
fn main() {
    let prices = vec![12.0, 45.5, 8.25, 30.0];

    let total: f64 = prices.iter().sum();
    let expensive = prices.iter().filter(|p| **p > 20.0).count();
    let discounted: Vec<f64> = prices.iter().map(|p| p * 0.9).collect();
    let has_cheap = prices.iter().any(|p| *p < 10.0);

    println!("{total} {expensive} {discounted:?} {has_cheap}");
}
```

The `**p` and `*p` are there because `iter()` yields references, and `filter` borrows each item once more. When the dereferencing gets in the way, `.copied()` right after `iter()` turns each `&f64` into an `f64`.

`collect` needs to know which collection to gather into, which is why `discounted` has its type written out. It can also gather text: `.collect::<String>()` glues together a sequence of characters or strings.

## Iterators are lazy

An adapter on its own does nothing. `map` only builds the iterator; the closure runs when someone asks for the items, one at a time. An iterator that is built and never consumed is almost always a mistake, and the compiler warns you:

```rust,aviso
fn main() {
    let v = vec![1, 2, 3];
    v.iter().map(|x| x * 2);
}
```

That is why chains end in a consumer. And it is why you can chain several adapters without creating intermediate lists: each item goes through the whole chain before the next one starts.

```rust
fn main() {
    let text = "a soft rain fell on the old garden";
    let initials: String = text
        .split_whitespace()
        .filter(|w| w.len() > 2)
        .map(|w| w.chars().next().unwrap().to_ascii_uppercase())
        .collect();
    println!("{initials}");
}
```

## An iterator of your own

Any type with a `next` becomes an iterator, and gets all the adapters and consumers for free:

```rust
struct Counter {
    current: u32,
    end: u32,
}

impl Iterator for Counter {
    type Item = u32;

    fn next(&mut self) -> Option<u32> {
        if self.current >= self.end {
            return None;
        }
        self.current += 1;
        Some(self.current)
    }
}

fn main() {
    let sum: u32 = Counter { current: 0, end: 5 }.filter(|n| n % 2 == 1).sum();
    println!("{sum}");
}
```

## Loop or iterator?

Compiled with optimizations, both usually give equivalent code: the compiler takes the chain apart and generates a loop like the one you would have written. And since there is no index, there is no index to check on every turn, which a loop with `v[i]` may have to do. The choice is about reading. A short chain that says what you want (*the prices above 20, counted*) is usually clearer than a `for` with helper variables. A loop with several special cases may be clearer as a loop.

## Summary

- `|x| x + 1` is a closure; it sees and captures the variables around the place where it was written, by `&`, `&mut` or ownership (`move`).
- `Fn`, `FnMut` and `FnOnce` say how a closure can be called; `impl Fn(i32) -> i32` takes one.
- An iterator has `next`, which returns an `Option`. `iter`, `iter_mut` and `into_iter` give `&T`, `&mut T` and `T`.
- Adapters (`map`, `filter`, `enumerate`, `zip`…) build; consumers (`sum`, `count`, `collect`, `any`…) ask for the items.
- Nothing runs until a consumer asks. `collect` needs the type of the collection.
