## One function for many types

Two functions that find the largest item in a list, one for numbers and one for characters, have the same body:

```rust
fn largest_i32(list: &[i32]) -> &i32 {
    let mut largest = &list[0];
    for item in list {
        if item > largest {
            largest = item;
        }
    }
    largest
}

fn largest_char(list: &[char]) -> &char {
    let mut largest = &list[0];
    for item in list {
        if item > largest {
            largest = item;
        }
    }
    largest
}

fn main() {
    println!("{} {}", largest_i32(&[34, 50, 25]), largest_char(&['y', 'm', 'q']));
}
```

A **generic** lets you write the body once, with a type left open. The type's name goes between `<` and `>` after the function name, and by convention it is a single capital letter, `T`:

```rust,compile_fail,E0369
fn largest<T>(list: &[T]) -> &T {
    let mut largest = &list[0];
    for item in list {
        if item > largest {
            largest = item;
        }
    }
    largest
}

fn main() {
    println!("{}", largest(&[34, 50, 25]));
}
```

The compiler refuses, and it is right to: `T` could be any type, and not every type can be compared with `>`. The function has to say what it requires of `T`. Comparison comes from a *trait* called `PartialOrd`, and the requirement is written `T: PartialOrd`:

```rust
fn largest<T: PartialOrd>(list: &[T]) -> &T {
    let mut largest = &list[0];
    for item in list {
        if item > largest {
            largest = item;
        }
    }
    largest
}

fn main() {
    println!("{} {} {}", largest(&[34, 50, 25]), largest(&['y', 'm', 'q']), largest(&["pear", "grape", "kiwi"]));
}
```

Now the function works for any type that can be compared, and only for those: calling it with a list of a type that does not implement `PartialOrd` is a compile error at the call site.

It just does not work for an empty list. The `list[0]` on the first line panics, and the signature does not warn the caller. The honest way is to return an `Option<&T>`, with `None` for the empty list, which is what `iter().max()` from the standard library does.

Generics cost nothing at run time. The compiler generates a copy of the function for each type you use, `largest` for `i32`, for `char` and for `&str`, as if you had written them by hand. The price is paid earlier: compiling takes longer and the executable grows. This is called *monomorphization*:

```figure monomorphization
A generic function becomes one copy for each type the program uses.
```

Structs and enums can be generic too, and you have already used several: `Vec<T>`, `Option<T>`, `Result<T, E>`, `HashMap<K, V>`.

```rust
struct Pair<T> {
    a: T,
    b: T,
}

impl<T: PartialOrd> Pair<T> {
    fn largest(&self) -> &T {
        if self.a >= self.b { &self.a } else { &self.b }
    }
}

fn main() {
    let grades = Pair { a: 7.5, b: 9.0 };
    let names = Pair { a: "Bea", b: "Ana" };
    println!("{} {}", grades.largest(), names.largest());
}
```

The `impl<T: PartialOrd>` says these methods exist for every `Pair<T>` in which `T` can be compared.

## Traits

A **trait** describes a behavior that several types can share: a set of methods, with their signatures, that each type implements in its own way. It is what other languages call an interface.

```rust,playground
trait Summary {
    fn summarize(&self) -> String;
}

struct Article {
    headline: String,
    paper: String,
}

struct Message {
    author: String,
    text: String,
}

impl Summary for Article {
    fn summarize(&self) -> String {
        format!("{}, in the {}", self.headline, self.paper)
    }
}

impl Summary for Message {
    fn summarize(&self) -> String {
        format!("{}: {}", self.author, self.text)
    }
}

fn main() {
    let a = Article { headline: String::from("Rain returns to the city"), paper: String::from("Daily Herald") };
    let m = Message { author: String::from("ana"), text: String::from("be there at 9") };
    println!("{}", a.summarize());
    println!("{}", m.summarize());
}
```

`impl Summary for Article` promises that `Article` has every method of the trait. Leaving one out is an error:

```rust,compile_fail,E0046
trait Summary {
    fn summarize(&self) -> String;
    fn author(&self) -> String;
}

struct Message {
    author: String,
    text: String,
}

impl Summary for Message {
    fn summarize(&self) -> String {
        format!("{}: {}", self.author, self.text)
    }
}

fn main() {}
```

## Default implementations

A trait can provide the body of a method. Every type that implements the trait gets that method for free, and can replace it with its own. The default body can call the trait's other methods, even the ones that have no body:

```rust
trait Summary {
    fn author(&self) -> String;

    fn summarize(&self) -> String {
        format!("(Read more from {})", self.author())
    }
}

struct Message {
    author: String,
}

impl Summary for Message {
    fn author(&self) -> String {
        format!("@{}", self.author)
    }
}

fn main() {
    let m = Message { author: String::from("ana") };
    println!("{}", m.summarize());
}
```

## Traits as parameters

The payoff of a trait shows up in a function that accepts any type that implements it. There are two ways to write that, and they mean the same thing:

```rust
trait Summary {
    fn summarize(&self) -> String;
}

struct Message {
    author: String,
    text: String,
}

impl Summary for Message {
    fn summarize(&self) -> String {
        format!("{}: {}", self.author, self.text)
    }
}

fn notify(item: &impl Summary) {
    println!("Breaking news! {}", item.summarize());
}

fn notify_both<T: Summary>(a: &T, b: &T) {
    println!("{} / {}", a.summarize(), b.summarize());
}

fn main() {
    let m = Message { author: String::from("ana"), text: String::from("hi") };
    let r = Message { author: String::from("ben"), text: String::from("hello") };
    notify(&m);
    notify_both(&m, &r);
}
```

`&impl Summary` is the short form. The `<T: Summary>` form is useful when two parameters must have the same type, as in `notify_both`. To require more than one trait, join them with `+`: `T: Summary + Clone`. When the list gets long, it can move after the signature, into a `where` clause:

```rust,ignore
fn compare<T, U>(a: &T, b: &U) -> bool
where
    T: Summary + PartialEq,
    U: Summary,
{
    // …
}
```

## Traits from the standard library

Much of what you have already used is a trait. `{:?}` works with types that implement `Debug`; `==`, with those that implement `PartialEq`; `.clone()`, with `Clone`. `#[derive(…)]` writes these implementations for you, for the traits that have an obvious implementation: `Debug`, `Clone`, `Copy`, `PartialEq`, `Eq`, `PartialOrd`, `Ord`, `Hash` and `Default`.

`{}` uses the `Display` trait, which has no `derive`, because there is no obvious way to show a type of yours to a person:

```rust,compile_fail,E0277
struct Point {
    x: i32,
    y: i32,
}

fn main() {
    let p = Point { x: 1, y: -2 };
    println!("{p}");
}
```

Implementing `Display` means writing one method, `fmt`, which receives where the text goes and writes to it with `write!`:

```rust
use std::fmt;

struct Point {
    x: i32,
    y: i32,
}

impl fmt::Display for Point {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        write!(f, "({}, {})", self.x, self.y)
    }
}

fn main() {
    let p = Point { x: 1, y: -2 };
    println!("{p}");
    let text = p.to_string();
    println!("{} bytes", text.len());
}
```

A type that implements `Display` also gets `to_string()`; the next chapter shows where it comes from.

## The ? operator converts errors with From

In the chapter *Errors with Result*, `?` needed a `map_err` to turn the `ParseIntError` into the program's own error. The `From` trait teaches that conversion once, and `?` uses it on its own:

```rust
use std::num::ParseIntError;

enum AgeError {
    NotANumber(ParseIntError),
    Negative(i32),
}

impl From<ParseIntError> for AgeError {
    fn from(error: ParseIntError) -> Self {
        AgeError::NotANumber(error)
    }
}

fn parse_age(text: &str) -> Result<i32, AgeError> {
    let age = text.trim().parse::<i32>()?;
    if age < 0 {
        return Err(AgeError::Negative(age));
    }
    Ok(age)
}

fn main() {
    for text in ["31", "thirty", "-4"] {
        match parse_age(text) {
            Ok(age) => println!("{age} years old"),
            Err(AgeError::NotANumber(e)) => println!("{text:?}: {e}"),
            Err(AgeError::Negative(n)) => println!("{n} is not an age"),
        }
    }
}
```

`?` always runs the error through `From::from` before returning it. When the two types are the same, the conversion returns the value itself. When they are not, it needs an implementation that goes from one to the other, and without one the program does not compile:

```figure question-from
`?` runs the error through `From` before returning it.
```

## Summary

- `fn f<T>(…)` writes one function for many types; `T: Trait` says what it requires of them.
- A trait is a set of methods; `impl Trait for Type` implements them, and leaving one out is an error.
- Methods with a default body come for free and can be replaced.
- `&impl Trait` or `<T: Trait>` accept any type that implements the trait; `+` and `where` combine requirements.
- `derive` implements the obvious traits; `Display` is implemented by hand and gives you `to_string()`.
- `From` teaches `?` to convert one error into another.
