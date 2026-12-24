## Two kinds of error

Some failures are bugs in the program: an index past the end of a list, a calculation that should never give zero. Others are part of the world: the user types "twelve" where a number was expected, the file does not exist, the network is down. Many languages handle both with exceptions. Rust keeps them apart:

- a **panic** is for what cannot be fixed: the program stops and shows where;
- a **`Result`** is for what can go wrong and should be handled: the function returns either the success or the error, and the caller decides what to do.

You have already seen panics: `v[10]` on a list of three items, `&text[..4]` in the middle of a letter. You can also cause one on purpose, with `panic!`:

```rust,should_panic
fn main() {
    let stock = 0;
    if stock == 0 {
        panic!("stock must never reach zero here");
    }
}
```

## Result

`Result` is an enum from the standard library, with two variants, and it is in the prelude:

```rust,ignore
enum Result<T, E> {
    Ok(T),
    Err(E),
}
```

`T` is the type of the value when things go right, and `E` is the type of the error. `parse`, which turns text into a number, returns a `Result`, because not every text is a number:

```rust
fn main() {
    for text in ["42", "4x2", ""] {
        match text.parse::<i32>() {
            Ok(n) => println!("{text:?} becomes {n}"),
            Err(e) => println!("{text:?} is not a number: {e}"),
        }
    }
}
```

The `::<i32>` says which type the text should become. The error `e` is a `ParseIntError`, which knows how to describe itself: invalid digit, empty string, number too large for the type.

Just like `Option`, a `Result` does not let you use the value without first going through the error case. And the compiler warns you when a `Result` is thrown away without being looked at:

```rust,aviso
fn main() {
    "12".parse::<i32>();
}
```

## unwrap and expect

Handling every error with `match` gets long. When an error should not happen, or in a test or a prototype, there are two shortcuts. `unwrap` returns the value inside `Ok` and panics on `Err`; `expect` does the same, but with your own message in the panic:

```rust,should_panic
fn main() {
    let age: u32 = "thirty".parse().expect("age must be a number");
    println!("{age}");
}
```

The `expect` message says what was expected, which helps you find the bug. In a real program, prefer it to `unwrap`, and prefer either of them to a `match` only when the error really means a bug. Text the user typed is not that case.

As with `Option`, there is `unwrap_or(value)`, which swaps the error for a default value. And `is_ok()` and `is_err()` tell you which variant it is, as `is_some()` and `is_none()` do for `Option`.

## Passing the error on with ?

Often, the function that runs into the error is not the one that knows what to do with it. It returns a `Result` too, and the error goes up to the caller:

```rust
use std::num::ParseIntError;

fn add(a: &str, b: &str) -> Result<i32, ParseIntError> {
    let x: i32 = match a.trim().parse() {
        Ok(n) => n,
        Err(e) => return Err(e),
    };
    let y: i32 = match b.trim().parse() {
        Ok(n) => n,
        Err(e) => return Err(e),
    };
    Ok(x + y)
}

fn main() {
    println!("{:?}", add("2", " 40 "));
    println!("{:?}", add("2", "forty"));
}
```

That `match` which either returns the error or carries on with the value is so common that it has an operator. The `?` after a `Result` does exactly that: on `Ok`, it hands over the value; on `Err`, it leaves the function returning the error.

```rust,playground
use std::num::ParseIntError;

fn add(a: &str, b: &str) -> Result<i32, ParseIntError> {
    let x: i32 = a.trim().parse()?;
    let y: i32 = b.trim().parse()?;
    Ok(x + y)
}

fn main() {
    println!("{:?}", add("2", " 40 "));
    println!("{:?}", add("2", "forty"));
}
```

`?` only works in a function that also returns a `Result` (or an `Option`, when used on an `Option`): it needs somewhere to send the error. In `main`, which returns nothing, it does not compile:

```rust,compile_fail,E0277
fn main() {
    let n: i32 = "5".parse()?;
    println!("{n}");
}
```

Either `main` handles the error with `match`, or it starts returning a `Result`. When `main` returns an `Err`, the program ends with an error code and shows the error:

```rust
use std::num::ParseIntError;

fn main() -> Result<(), ParseIntError> {
    let n: i32 = "5".parse()?;
    println!("{n}");
    Ok(())
}
```

`Ok(())` is success with no value: `()` is the empty tuple, the "nothing" that a function with no return value returns.

## An error type of your own

A function's error can have more than one cause, and the caller may want to handle each one differently. An enum describes that well:

```rust
use std::num::ParseIntError;

enum SignupError {
    EmptyName,
    InvalidAge(ParseIntError),
    Underage(u32),
}

fn sign_up(name: &str, age: &str) -> Result<String, SignupError> {
    if name.trim().is_empty() {
        return Err(SignupError::EmptyName);
    }
    let age: u32 = age.trim().parse().map_err(SignupError::InvalidAge)?;
    if age < 18 {
        return Err(SignupError::Underage(age));
    }
    Ok(format!("{name}, {age} years old"))
}

fn main() {
    for (name, age) in [("Ana", "31"), ("", "40"), ("Sam", "x"), ("Bea", "15")] {
        match sign_up(name, age) {
            Ok(record) => println!("signed up: {record}"),
            Err(SignupError::EmptyName) => println!("the name is missing"),
            Err(SignupError::InvalidAge(e)) => println!("age {age:?}: {e}"),
            Err(SignupError::Underage(n)) => println!("{name} is only {n}"),
        }
    }
}
```

`map_err` transforms the error of a `Result` and leaves the `Ok` as it is. Here, it wraps the `ParseIntError` in the `InvalidAge` variant, and `?` then returns a `SignupError`, which is the function's error type. The traits chapter shows how to teach `?` to do that conversion by itself.

## Converting between Option and Result

The two show up together all the time, and there are methods to go from one to the other:

```rust
fn main() {
    let grades = [7, 4, 9];
    let first_low: Result<&i32, &str> = grades.iter().find(|n| **n < 5).ok_or("no low grade");
    println!("{first_low:?}");

    let number: Option<i32> = "12a".parse().ok();
    println!("{number:?}");
}
```

`ok_or(error)` turns an `Option` into a `Result`, using the given error in place of `None`. `ok()` goes the other way and discards the error. `|n| **n < 5` is a *closure*, a short function written on the spot; closures get a chapter of their own.

## When to panic

A rule that works in most cases:

- Does the error depend on something outside the program (what the user typed, a file, the network)? Return a `Result`. It will happen, and the caller needs to decide what to do.
- Does the error mean the program itself is wrong (a condition the code guarantees and that failed anyway)? A panic, with `expect` and a message saying what was expected, shows the bug where it is.

## Summary

- Panic for bugs, `Result<T, E>` for failures that are part of the world.
- `match` handles both cases; `unwrap` and `expect` panic on `Err`.
- `?` returns the error to the caller and only works in a function that also returns a `Result` (or an `Option`).
- An error enum describes the possible causes; `map_err` converts one error into another.
- `ok_or` goes from `Option` to `Result`, and `ok` goes back.
