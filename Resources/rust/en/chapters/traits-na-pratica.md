## Who owns the implementation

In the previous chapter, a `Point` got a `Display`. The next step for many people is giving one to a list, and it hits a wall:

```rust,compile_fail,E0117
use std::fmt;

impl fmt::Display for Vec<i32> {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        write!(f, "{} numbers", self.len())
    }
}

fn main() {}
```

E0117 is the **orphan rule**: to write `impl Trait for Type`, the trait or the type has to belong to your crate. `Display` and `Vec` both belong to the standard library, and the implementation would have no owner, an orphan.

```figure orphan-rule
Tap a cell: only the one with two outside things is refused.
```

The way out is the newtype from the chapter *Structs and methods*. A struct with a single field, wrapped around the outside type, is a type of yours:

```rust
use std::fmt;

struct List(Vec<i32>);

impl fmt::Display for List {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        for (i, number) in self.0.iter().enumerate() {
            if i > 0 {
                write!(f, ", ")?;
            }
            write!(f, "{number}")?;
        }
        Ok(())
    }
}

fn main() {
    println!("{}", List(vec![7, 9, 4]));
}
```

The wrapper takes no extra memory. The price is elsewhere: `List` does not have the methods of `Vec`, and whoever needs them goes through the field, `self.0`.

## Associated types

The `Iterator` trait, the one behind everything a `for` goes over, has a line you have not seen yet:

```rust
struct Countdown {
    left: u32,
}

impl Iterator for Countdown {
    type Item = u32;

    fn next(&mut self) -> Option<u32> {
        if self.left == 0 {
            return None;
        }
        self.left -= 1;
        Some(self.left + 1)
    }
}

fn main() {
    let countdown = Countdown { left: 3 };
    for n in countdown {
        print!("{n} ");   // 3 2 1
    }
    println!();
}
```

`type Item` is an **associated type**: the trait leaves a type open, and each implementation fills it in. It looks like a generic, and the difference is in how many times you can answer. `From<T>` is generic, and `From<f64>` and `From<i32>` are two different traits. A type can implement both:

```rust
struct Celsius(f64);

impl From<f64> for Celsius {
    fn from(degrees: f64) -> Self {
        Celsius(degrees)
    }
}

impl From<i32> for Celsius {
    fn from(degrees: i32) -> Self {
        Celsius(f64::from(degrees))
    }
}

fn main() {
    println!("{} {}", Celsius::from(36.5).0, Celsius::from(20).0);
}
```

`Iterator`, on the other hand, is a single trait, and a type says only once what it goes over:

```rust,compile_fail,E0119
struct Die;

impl Iterator for Die {
    type Item = u8;
    fn next(&mut self) -> Option<u8> {
        Some(4)
    }
}

impl Iterator for Die {
    type Item = String;
    fn next(&mut self) -> Option<String> {
        Some(String::from("four"))
    }
}

fn main() {}
```

E0119 says *conflicting implementations of trait `Iterator` for type `Die`*: two implementations of the same trait for the same type. `From` gets away with it because `From<f64>` and `From<i32>` are two different traits.

The gain goes to the user of the type. Since there is only one answer, `countdown.next()` already has a definite type, and nobody has to write it. Use an associated type when the answer depends only on the type that implements the trait, and a generic when it makes sense to have several. To require an answer, the sign is `=`: `impl Iterator<Item = u32>` is "anything that goes over `u32`".

## Implementations for everyone

Implementing `Display` gives you `to_string()` as a present. The present is one line of the standard library, `impl<T: Display> ToString for T`: for every type `T` that has `Display`, here is `ToString`. This is called a *blanket* implementation, because it covers them all, and you can write your own:

```rust
use std::fmt::Display;

trait Shout {
    fn shout(&self) -> String;
}

impl<T: Display> Shout for T {
    fn shout(&self) -> String {
        self.to_string().to_uppercase() + "!"
    }
}

fn main() {
    println!("{} {} {}", "hi".shout(), 42.shout(), 'x'.shout());
}
```

The trait is yours, so the orphan rule lets it through, and the text, the number and the letter got the method in one go. The rule has no exceptions: a type with `Display` cannot have a `Shout` of its own, because there would be two answers to the same question, E0119 again.

`From` and `Into` are tied together in the same way. `Into` is the same conversion seen from the other side: `Celsius::from(20)` and `let c: Celsius = 20.into()` do the same thing. The library has an `Into` for everything that has a `From`, and that is why you always implement `From`. `Into` shows up more in parameters, when the function takes whatever can be converted:

```rust
fn sign_up(name: impl Into<String>) -> String {
    let name: String = name.into();
    format!("{name} joined")
}

fn main() {
    println!("{}", sign_up("Ana"));
    println!("{}", sign_up(String::from("Sam")));
}
```

## Operators are traits

Adding two numbers with `+` looks like part of the language, but it is a trait, `std::ops::Add`. Implementing it gives `+` to a type of yours:

```rust,playground
use std::ops::Add;

#[derive(Debug, Clone, Copy, PartialEq)]
struct Point {
    x: i32,
    y: i32,
}

impl Add for Point {
    type Output = Point;

    fn add(self, other: Point) -> Point {
        Point { x: self.x + other.x, y: self.y + other.y }
    }
}

fn main() {
    let a = Point { x: 1, y: 2 };
    let b = Point { x: 10, y: 20 };
    println!("{:?}", a + b);
    println!("{}", a + b == Point { x: 11, y: 22 });
}
```

`Output` is an associated type: what the addition returns. The `==` came from the `derive`, which wrote a `PartialEq`. Each operator has its trait, and the compiler swaps one for the other:

```figure operator-to-method
Pick an operator and see the method call it becomes.
```

The right side does not have to be of the same type. `Add` is generic over it, and when you say nothing it is the type itself. To multiply a point by a number, the implementation is `impl Mul<i32> for Point`, and a type can have several of these, one per right side.

An operator hides a function call, and the reader trusts what the symbol means. Use one when the sum really is a sum: money, points, durations. A `+` that puts an item in a list or writes to a file compiles just the same, and a method with a name would say much more.

## Returning a trait

`impl Trait` also works in place of the type a function returns:

```rust
fn squares(up_to: u32) -> impl Iterator<Item = u32> {
    (1..=up_to).map(|n| n * n)
}

fn main() {
    for s in squares(4) {
        print!("{s} ");   // 1 4 9 16
    }
    println!();
}
```

`map` takes a calculation and returns an iterator that does it on each item; the chapter *Closures and iterators* covers it. The type of that iterator includes the type of the closure `|n| n * n`, which has no name, so the full signature could not even be written. `impl Iterator<Item = u32>` says what matters: there is a type, it goes over `u32`, and which one it is stays with the function.

In a parameter, the caller picks the type. In the return, the function does, and it picks **one**. Two paths with different types will not do, even if both are iterators:

```rust,compile_fail,E0308
fn count(up: bool) -> impl Iterator<Item = u32> {
    if up { 1..=3 } else { (1..=3).rev() }
}

fn main() {
    for n in count(true) {
        print!("{n} ");
    }
}
```

The compiler needs to know how much space the value takes, and each type has its own size. When the choice can only be made at run time, the answer is `dyn`, from the chapter *Trait objects*.

## Summary

- `impl Trait for Type` requires the trait or the type to belong to your crate (E0117). A newtype solves it when neither does.
- Associated type: one answer per implementation, like `Item`. Generic: several, as in `From<T>`. Two for the same question is E0119.
- `impl<T: Display> MyTrait for T` holds for every type with `Display`. Implement `From` and `Into` comes along.
- `a + b` is `Add::add(a, b)`. Each operator is a trait that a type of yours can have.
- `-> impl Trait` returns a type that the function picks and does not name: a single one for every path.
