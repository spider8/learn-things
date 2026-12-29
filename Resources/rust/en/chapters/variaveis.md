## Names for values

`let` gives a name to a value. The compiler infers the type from the value and from how it is used, so most of the time you do not need to write it. When you do, or when you want to make it clear, the type goes after a colon:

```rust
let year = 2024;         // i32: the default integer type
let price: f64 = 9.90;   // explicit annotation
let active = true;       // bool
println!("{year} {price} {active}");
```

This "naming" has a technical term that shows up in the compiler's messages: *binding*, the link between a name and a value. The official book and the compiler talk a lot about *bind* and *binding*; when you see them, think "the name that `let` created".

A variable must be given a value before it is read. Rust has no implicit default value and no `null`: reading a variable that might not have been initialized is a compile error.

```rust,compile_fail,E0381
let total: i32;
println!("{total}");
```

## Immutable by default

Every variable starts out immutable. Once `let` binds the name to the value, the value does not change:

```rust,compile_fail,E0384
let attempts = 0;
attempts = attempts + 1;
println!("{attempts}");
```

The error is E0384, *cannot assign twice to immutable variable*. Look at the `help` in the message: the compiler suggests exactly the fix, `let mut`.

There is a reason for this choice. When a value cannot change, whoever reads the code knows that what they saw at the declaration holds until the end, without hunting for assignments scattered through the function. The compiler relies on it too: much of what Rust guarantees about memory and threads depends on knowing who can change what.

## let mut

For a value that changes, ask for it with `mut`:

```rust
let mut attempts = 0;
attempts += 1;
attempts += 1;
println!("{attempts} attempts");
```

`mut` is a signal to the reader: something is going to change here. Use it when you need it, and only when you need it. If you declare `mut` and never change the value, the compiler warns you (`variable does not need to be mutable`).

## Shadowing

A new `let` with a name that already exists creates a **new** variable that hides the previous one. This is called *shadowing*:

```rust,playground
let x = 5;
let x = x + 1;      // a new x, computed from the old one
{
    let x = x * 2;  // inside the block, another x
    println!("inside the block: {x}");
}
println!("outside the block: {x}");
```

Inside the braces, `x` is 12; when the block ends, the inner `x` ceases to exist and the outer one, which is 6, becomes visible again. The first `x`, the one that is 5, also stays in memory until the end: it lost its name, not its place. With a number that costs nothing, but with a large text it is memory in use, and the chapter *Ownership* shows when it is given back.

Shadowing is not the same as changing. With `let`, each version of the name stays immutable, and the new one can even have a **different type**. That is useful when the same piece of data goes through stages, like text that becomes a number:

```rust
let age = "  32 ";
let age = age.trim();                  // still text: "32"
let age: u32 = age.parse().unwrap();   // now a number
println!("in a year: {}", age + 1);
```

With `mut` this does not work, because a mutable variable changes its value but never its type:

```rust,compile_fail,E0308
let mut spaces = "   ";
spaces = spaces.len();
println!("{spaces}");
```

The error is E0308, *mismatched types*: the compiler expected a `&str`, which is the type of the text, and got a `usize`, the type of a length. The figure shows where the difference comes from:

```figure shadow-vs-mut
A new `let` makes another place; `mut` writes into the same one.
```

> The `.unwrap()` in the example above means "if the conversion fails, stop the program". `parse` can fail on text like `"thirty"`, and the chapter *Errors with Result* shows the alternatives. For now, `unwrap` will do.

## Constants

A constant is declared with `const`, always with its type written out, and the name is in uppercase with underscores:

```rust
const SECONDS_PER_HOUR: u32 = 60 * 60;
const MAX_ATTEMPTS: u8 = 3;

fn main() {
    println!("{SECONDS_PER_HOUR} seconds, {MAX_ATTEMPTS} attempts");
}
```

Three things set a constant apart from an immutable variable. A constant never accepts `mut`. Its value must be computable at compile time, so it can be arithmetic like `60 * 60`, but not the result of reading a file. And it can be declared outside any function, so it applies to the whole file. Use constants for the numbers that mean something in your program, instead of scattering `3600` through the code.

A `const` does not take up a fixed place in memory: the compiler copies the value to every spot where it is used. There is also `static`, which is declared the same way and is the opposite: a single place, with an address that holds from the beginning to the end of the program. It is what you use when every part of the program has to look at the same piece of data, and not at equal copies.

## Scope

A variable exists from its `let` to the end of the block it was declared in. Outside that block, the name simply does not exist:

```rust,compile_fail,E0425
fn main() {
    {
        let message = "only in here";
        println!("{message}");
    }
    println!("{message}");
}
```

Error E0425, *cannot find value*, is the same one you get for a misspelled name: to the compiler, outside the block, `message` was never declared. This idea of scope will grow in importance: in the chapter *Ownership*, the end of a scope is the moment a value's memory is given back.

## Summary

- `let` binds a name to a value; the type is usually inferred.
- Variables are immutable until you ask for `mut`.
- A new `let` with the same name shadows the previous one, and can change the type.
- `const` is for fixed values, known at compile time, with an explicit type.
- A name is valid until the end of the block where it was declared.
