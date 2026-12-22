## Grouping data that belongs together

A tuple groups values of different types, but its fields have no names: `(String, u32, bool)` does not say whether the number is the age or the year the account was created. A **struct** is the same idea with names. First you declare its shape, once, outside the functions:

```rust
struct User {
    name: String,
    email: String,
    logins: u32,
    active: bool,
}

fn main() {
    let ana = User {
        name: String::from("Ana"),
        email: String::from("ana@example.com"),
        logins: 1,
        active: true,
    };
    println!("{} <{}>: {} logins, active: {}", ana.name, ana.email, ana.logins, ana.active);
}
```

To create a value, an *instance*, every field has to get a value, in any order. Leaving one out is an error:

```rust,compile_fail,E0063
struct Point {
    x: i32,
    y: i32,
}

fn main() {
    let p = Point { x: 3 };
    println!("{}", p.x);
}
```

E0063 says *missing field `y` in initializer of `Point`*. It is the same rule as for variables: in Rust, nothing comes into existence without a value.

## Mutability belongs to the whole instance

You cannot mark just one field as mutable. If the variable is `mut`, every field can change; if it is not, none can:

```rust
struct Counter {
    name: String,
    value: u32,
}

fn main() {
    let mut clicks = Counter { name: String::from("clicks"), value: 0 };
    clicks.value += 1;
    clicks.value += 1;
    println!("{}: {}", clicks.name, clicks.value);
}
```

## Shorthands when creating

When a variable has the same name as the field, the name alone is enough. This is common in a function that builds the struct from its parameters:

```rust
struct User {
    name: String,
    email: String,
    logins: u32,
}

fn new_user(name: String, email: String) -> User {
    User { name, email, logins: 0 }
}

fn main() {
    let u = new_user(String::from("Bea"), String::from("bea@example.com"));
    println!("{} {} {}", u.name, u.email, u.logins);
}
```

And to create an instance that looks like another one, `..other` at the end fills in the missing fields with the other one's:

```rust,compile_fail,E0382
struct User {
    name: String,
    email: String,
    logins: u32,
}

fn main() {
    let ana = User { name: String::from("Ana"), email: String::from("ana@x.com"), logins: 3 };
    let copy = User { email: String::from("ana@y.com"), ..ana };
    println!("{} {}", copy.name, copy.logins);
    println!("{}", ana.name);
}
```

Careful: `..ana` works like a field-by-field assignment. `logins` is a `u32`, which is `Copy`, so it is copied. `name` is a `String`, so it is **moved** into `copy`. After that, `ana.name` is no longer valid, and the last `println!` gives E0382. `ana.email` and `ana.logins` are still valid, because the email did not come from `ana` and the number was copied.

## Tuple structs

Sometimes field names add nothing, but a name for the type helps. A tuple struct has numbered fields, like a tuple, and a name of its own:

```rust,compile_fail,E0308
struct Meters(f64);
struct Feet(f64);

fn area(side: Meters) -> f64 {
    side.0 * side.0
}

fn main() {
    let height = Feet(10.0);
    println!("{}", area(height));
}
```

`Meters` and `Feet` hold the same `f64`, but they are different types, and passing one in place of the other is E0308. A type like this, which wraps another just to give it a name, is called a *newtype*. It is a cheap way to make the compiler reject mixed-up units, which with two bare `f64`s would slip through silently.

## Printing a struct

The `{}` in `println!` does not know how to show a struct of yours, because there is no single obvious way to do it. `{:?}` shows the debug format, but only for types that ask for it:

```rust,compile_fail,E0277
struct Point {
    x: i32,
    y: i32,
}

fn main() {
    let p = Point { x: 1, y: 2 };
    println!("{p:?}");
}
```

E0277 says that `Point` *doesn't implement `Debug`*, and the `help` brings the fix: the line `#[derive(Debug)]` before the struct. It asks the compiler to write the code that prints every field for you.

```rust
#[derive(Debug)]
struct Point {
    x: i32,
    y: i32,
}

fn main() {
    let p = Point { x: 1, y: 2 };
    println!("{p:?}");
    println!("{p:#?}");   // one field per line
#     let _ = p.x + p.y;
}
```

`derive` works for other capabilities too. The ones you will see most: `Clone` (allows `.clone()`), `PartialEq` (allows comparing with `==`, and therefore `assert_eq!`) and `Copy` (requires all fields to be `Copy`). The traits chapter explains what is behind them.

## Moving or copying a struct

A struct of yours moves on assignment, like a `String`, even if all its fields are `Copy`. This one has a single `u8` field and moves at `let b = a`. The `.0` reads the first field:

```rust,compile_fail,E0382
struct Age(u8);

fn main() {
    let a = Age(25);
    let b = a;
    println!("{} {}", a.0, b.0);
}
```

Since the field is `Copy`, `derive` can implement `Clone` and `Copy` for the struct. Now both names stay valid:

```rust,playground
#[derive(Clone, Copy)]
struct Age(u8);

fn main() {
    let a = Age(25);
    let b = a;
    println!("{} {}", a.0, b.0);
}
```

## Methods

Functions that work with a struct can live next to it, in an `impl` block. They become **methods**, called with a dot:

```rust
struct Rectangle {
    width: u32,
    height: u32,
}

impl Rectangle {
    fn area(&self) -> u32 {
        self.width * self.height
    }

    fn double(&mut self) {
        self.width *= 2;
        self.height *= 2;
    }

    fn square(side: u32) -> Self {
        Self { width: side, height: side }
    }
}

fn main() {
    let mut screen = Rectangle { width: 16, height: 9 };
    println!("area: {}", screen.area());
    screen.double();
    println!("after doubling: {}", screen.area());
    let tile = Rectangle::square(20);
    println!("tile: {}", tile.area());
}
```

The first parameter of a method says what it does with the instance, with the same ownership rules as in the previous chapters:

- `&self` only reads. It is the most common case.
- `&mut self` changes it, which is why `screen` has to be `let mut`.
- `self` takes ownership, and the instance is no longer valid after the call. It is for methods that turn the value into something else.

`screen.area()` is just a shorter way to write `Rectangle::area(&screen)`: the compiler adds the `&` or `&mut` the method asks for.

A function inside the `impl` without `self`, like `square`, is an **associated function**. You call it with `::` and the type's name, and it usually creates instances. The name `new` is the convention for the main constructor: `Rectangle::new(16, 9)`. `Self` inside the `impl` is an alias for the block's type.

## Where the fields live

A struct holds its fields inside itself, in a single piece of memory; here, on the stack. A `String` field brings its pointer, `len` and `cap` into the struct, and the characters stay on the heap, as always:

```memoria
main
  name: -> a  len 3, cap 3
  logins: 1
  active: true
heap
  a: [A n a]
```

The diagram shows the fields of `ana` as if they were variables: a piece of the stack each. The `email` is left out to keep the diagram small; it is another `String`, with its own block on the heap. When `ana` goes out of scope, the `String` holding the name is dropped along with it. A struct owns its fields.

The size of a struct is not always the sum of its fields. Each type has an **alignment**, the multiples of an address where it can start, and the compiler pads the struct with empty bytes to respect it. It may also move the fields around to waste less, so the order you write them in is not a promise about memory:

```rust
use std::mem::size_of;

struct User {
    name: String,
    logins: u32,
    active: bool,
}

fn main() {
    let sum = size_of::<String>() + size_of::<u32>() + size_of::<bool>();
    println!("fields: {sum} bytes, struct: {} bytes", size_of::<User>());
#   let u = User { name: String::new(), logins: 0, active: true };
#   let _ = (u.name, u.logins, u.active);
}
```

On a 64-bit machine this prints 29 and 32: the three extra bytes are padding, because a `String` has to start at a multiple of 8.
