## Integers with a size

Rust has an integer type for each size, signed and unsigned. The name says it all: `i` for signed integers, `u` for unsigned, and the number of bits.

- `i8`, `i16`, `i32`, `i64`, `i128`: signed. An `i8` goes from −128 to 127.
- `u8`, `u16`, `u32`, `u64`, `u128`: only positive numbers and zero. A `u8` goes from 0 to 255.
- `isize` and `usize`: the size of a memory address on the machine, 64 bits on a current Mac. `usize` is the type of indexes and lengths: `len()` on a string or a list returns a `usize`.

With no other clue, an integer is an `i32`. Literals accept underscores to separate thousands, and a suffix with the type:

```rust
let population = 215_300_000u64;
let byte = 0xFFu8;          // hexadecimal: 255
let mask = 0b1010_1010;     // binary: 170, an i32
println!("{population} {byte} {mask}");
println!("u8 goes from {} to {}", u8::MIN, u8::MAX);
```

In a `u8`, the eight bits are worth 128, 64, 32, 16, 8, 4, 2 and 1, and the number is the sum of the ones that are on. An `i8` has the same eight bits, with a single difference: the leftmost one is worth −128. Hence the range from −128 to 127, and hence −1 being `11111111`, which is −128 plus 127. This way of storing negatives is called *two's complement*, and every `i` type uses it.

Numbers with a decimal point are `f64` (the default) and `f32`. They store the fraction as a sum of halves: 1/2, 1/4, 1/8 and so on. Some numbers that are simple in base 10 do not fit in such a sum, and `0.1` is one of them. What gets stored is the closest value, and the error shows up in a calculation:

```rust
let sum = 0.1 + 0.2;
println!("{sum}");                             // 0.30000000000000004
println!("{}", sum == 0.3);                    // false
println!("{}", (sum - 0.3_f64).abs() < 1e-9);  // true
```

That is why floats are not compared with `==`, but with a tolerance, as in the last line. And money is stored in cents, in an integer: $0.10 is the number 10, exact.

A `bool` is `true` or `false`. And a `char` holds one **Unicode scalar value**, in single quotes, and takes up 4 bytes. An accented letter like `é` and most emoji fit in a `char`; some symbols that look like one, such as flags, are sequences of several:

```rust
let average = 7.5;          // f64
let letter = 'é';
let crab = '🦀';
println!("{average} {letter} {crab}");
```

## When the result does not fit

Adding 1 to a `u8` that holds 255 has no answer that fits in 8 bits. What happens depends on the compilation mode. In debug mode, the mode of `cargo run` and of the app, the program stops with a `panic!`:

```rust,should_panic
fn add(a: u8, b: u8) -> u8 {
    a + b
}

fn main() {
    println!("{}", add(200, 50));
    println!("{}", add(200, 100));
}
```

The first call prints 250; the second stops with *attempt to add with overflow*. In release mode (`--release`), the same arithmetic checks nothing and wraps around: 300 − 256 = 44. Neither is what you want in a program that may receive large numbers, so integers offer methods that say what to do:

```rust,playground
let a: u8 = 200;
println!("{:?}", a.checked_add(100));    // None: it did not fit
println!("{:?}", a.checked_add(50));     // Some(250)
println!("{}", a.saturating_add(100));   // 255: stops at the limit
println!("{}", a.wrapping_add(100));     // 44: wraps around, on purpose
```

```figure overflow-ring
Go past 255 and see what each method decides.
```

`checked_` returns an `Option`, which is either `Some(value)` or `None`. It is Rust's way of saying "there may be no result", and it gets a chapter of its own later on.

## Conversions are explicit

Rust does not convert one numeric type into another on its own, not even from `i32` to `i64`, where nothing would be lost. Adding a `u8` to a `u32` is a compile error. You do the converting, with `as`:

```rust
let age: u8 = 30;
let days: u32 = age as u32 * 365;
let grade = 8.7_f64;
println!("{days} days");
println!("{}", grade as i32);         // 8: drops the fractional part
println!("{}", grade.round() as i32); // 9: rounds first
println!("{}", 300_i32 as u8);        // 44: keeps only the low 8 bits
```

`as` never fails, and that is why it can lose information. From a large integer to a small one, it keeps the low bits and throws away the others; between a signed and an unsigned type of the same size, the bits stay the same and only the reading changes. From a float to an integer the rule is different: it drops the fractional part and stops at the limit of the type.

```figure cast-bits
Between integers, `as` keeps the low bits and drops the rest. Tap a bit to flip it.
```

When the conversion loses nothing, prefer `u32::from(age)`, which only compiles in those cases. And integer division gives an integer: `7 / 2` is `3`. To get `3.5`, convert before dividing.

## Tuples and arrays

A tuple groups a few values, which can have different types, into a single value. The elements are read by position or taken apart with a `let`:

```rust
let point: (i32, i32) = (3, -2);
let person = ("Ana", 31, 1.68);
println!("x = {}, y = {}", point.0, point.1);
let (name, age, height) = person;
println!("{name}, {age} years old, {height} m");
```

An array has a fixed number of elements, all of the same type. Its type states both: `[i32; 5]` is five `i32`s.

```rust
let days = ["Mon", "Tue", "Wed", "Thu", "Fri"];
let zeros = [0u8; 4];       // four zeros
println!("{} days, the first is {}", days.len(), days[0]);
println!("{:?}", zeros);
```

Reading out of bounds does not read garbage from memory, as in C: the program checks the index and stops with a `panic!`.

```rust,should_panic
let grades = [7, 9, 6];
let i = grades.len();
println!("{}", grades[i]);
```

For lists that grow, Rust has `Vec`, which appears in the chapter *Vec, String and HashMap*.

## Functions

Functions are declared with `fn`, and their names follow `snake_case` style. Every parameter needs its type written out; the type of the returned value comes after `->`:

```rust
fn area(width: f64, height: f64) -> f64 {
    width * height
}

fn main() {
    let a = area(2.5, 4.0);
    println!("area: {a}");
}
```

Unlike with variables, the compiler does not infer types in function signatures. This is on purpose: the signature is the function's contract, and whoever calls it knows what goes in and what comes out without reading the body.

## Statements and expressions

Notice that `area` has no `return`. In Rust, almost everything is an **expression**: it produces a value. Arithmetic is an expression, so is a function call, and so is a block in curly braces: the value of the block is that of the last expression inside it.

```rust
let total = {
    let price = 40;
    let shipping = 12;
    price + shipping
};
println!("{total}");
```

A **statement** does something and produces no value. `let` is a statement, and a semicolon turns an expression into a statement, discarding its value. That is why the last line of the block above has no semicolon: it is the value of the block.

```figure block-value
The value leaves through the last line without a semicolon.
```

The same rule applies to a function body. One extra semicolon at the end, and the function no longer returns anything:

```rust,compile_fail,E0308
fn double(n: i32) -> i32 {
    n * 2;
}

fn main() {
    println!("{}", double(4));
}
```

Error E0308 comes with a label that explains everything: *implicitly returns `()` as its body has no tail or `return` expression*. The `()`, called the unit type, is the empty tuple, the "value" of something that returns nothing. And the `help` points to the semicolon to remove.

`return` exists and is for leaving a function early. At the end of the body, Rust style is to leave the last expression without a semicolon.

## if is an expression too

Because `if` produces a value, it replaces the ternary operator of other languages:

```rust
fn classify(grade: f64) -> &'static str {
    if grade >= 7.0 { "pass" } else if grade >= 4.0 { "retake" } else { "fail" }
}

fn main() {
    for grade in [8.5, 5.0, 2.5] {
        println!("{grade}: {}", classify(grade));
    }
}
```

Both branches must have the same type: an `if` that gives a number in one branch and text in the other does not compile. And the condition must be a `bool`; Rust does not treat `0` as false, nor an empty string as false. The `&'static str` type in the example is the type of text written in the code; it will make sense after the chapter *References and borrowing*, and for now it is enough to know that this is how you return fixed text.

## Summary

- Integers have their size and sign in the name (`u8`, `i32`, `usize`); the default is `i32`, and for floats it is `f64`.
- Overflow in debug mode is a `panic!`; `checked_`, `saturating_` and `wrapping_` say what to do.
- Conversions between numbers are always explicit, with `as` or `From`.
- Tuples group different types; arrays have a fixed size and check the index.
- Functions declare the types of their parameters and return value.
- Blocks and `if` are expressions; a semicolon discards the value.
