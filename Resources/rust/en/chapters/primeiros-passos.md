## Why Rust

Rust is a systems language: it compiles to machine code, has no garbage collector, and gives you control over where each value lives in memory, like C and C++. The difference is in what the compiler checks. Before it produces an executable, it proves that the program never reads memory that has already been freed, never writes to memory that another part of the code is reading, and never shares data between threads in a way that causes a data race. This matters because memory errors are around 70% of the serious security bugs in Chromium, a browser written mostly in C++, and half of those are uses of memory that had already been freed. In Rust that kind of error does not compile, and an index out of bounds, which can only be found at runtime, stops the program instead of reading someone else's memory. The exception is code marked `unsafe`, where the responsibility moves to whoever writes it; that is left for the last chapter.

Version 1.0 came out in 2015, born at Mozilla. Today the language is maintained by an open community and by the Rust Foundation, and it shows up where memory bugs are expensive: browsers, the Linux kernel, Android, cloud services, and command-line tools you may already use.

The price is a demanding compiler. It rejects programs that other languages would accept, and beginners spend a good deal of time reading error messages. This course was built around that: every example runs right here, every exercise is graded by the compiler and by tests, and the most common messages come with a plain-language explanation.

## A program

Every Rust program starts at the `main` function. Press **Run** on the block below: the `rustc` on your machine compiles the example and runs it.

```rust
fn main() {
    println!("Hello, Rust!");
}
```

Three details already show up here. Functions are declared with `fn`. The body goes between curly braces. And `println!` ends with an exclamation mark because it is not a function but a **macro**: a piece of code that generates other code during compilation. The exclamation mark is how you spot a macro when reading.

Each statement ends with a semicolon. Indentation is four spaces, by convention; the `rustfmt` tool formats code that way, and almost every Rust project follows what it does.

## From text to executable

Rust is compiled before it runs. The compiler is called `rustc`, and it turns the source file into a native executable that runs without Rust installed:

```console
$ rustc main.rs
$ ./main
Hello, Rust!
```

The work is done in stages, and each one only gets what the previous one accepted. First it reads the text and checks the syntax; then it finds out what each name and each macro means, checks the types and checks who owns each value. Only then does it generate machine code, with the help of LLVM, the same generator the `clang` compiler uses for C, and one last program, the *linker*, puts everything together in a single file.

```figure compile-pipeline
Each error shows up at the stage that finds it. Fix the three and see how far the program gets.
```

That is why it is normal to fix one error and see another one appear that was there all along.

Day to day, hardly anyone calls `rustc` directly. That job belongs to **Cargo**, the project manager that ships with Rust: it creates the folder structure, downloads dependencies (the *crates*), compiles, and runs the tests.

```console
$ cargo new hello
$ cd hello
$ cargo run
   Compiling hello v0.1.0
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.41s
     Running `target/debug/hello`
Hello, world!
```

`cargo new` generates a `Cargo.toml`, which describes the project, and a `src/main.rs` with a ready-made `main`. `cargo run` compiles in debug mode and runs the program.

There are two modes. Debug compiles quickly, does not optimize, and checks whether integer arithmetic overflows; the executable goes to `target/debug`. Release, with `cargo run --release`, takes longer to compile, optimizes, does not check for overflow, and writes to `target/release`: that is the one to measure performance with. There is also `cargo check`, which stops before generating machine code. Since that is the slowest stage, it is what you use while writing, just to see the errors.

`Cargo.toml` also states the project's **edition**. Editions are versions of the language that can change details of the syntax without breaking old code: each crate picks its own, and crates from different editions work together. The latest is 2024, and that is the edition the app compiles everything with.

> The chapter examples and the exercises do not use Cargo: each one is a single file, compiled directly by `rustc` with `--edition 2024`. For your own projects, outside the course, always use Cargo.

## Formatting macros

`println!` prints a line. The first argument is a fixed piece of text with placeholders in curly braces, and each `{}` is replaced by a value:

```rust
let language = "Rust";
let year = 2015;
println!("{} reached version 1.0 in {}.", language, year);
println!("{language} reached version 1.0 in {year}.");
```

Both lines print the same thing. In the second, the variable name goes inside the braces, which is usually easier to read. After a colon, inside the braces, comes the format:

```rust
let pi = 3.14159265;
let name = "Ana";
println!("pi to two decimal places: {pi:.2}");
println!("[{name:>6}] right-aligned in 6 columns");
println!("[{name:<6}] left-aligned");
println!("[{pi:*>8.2}] with asterisks in the space left over");
println!("{:?}", (1, "two", 3.0));
```

The parts of the format have a fixed order, and all of them are optional: the character that fills, the alignment (`<`, `^` for the center or `>`), the width, a dot with the number of decimal places and the type. So `{pi:*>8.2}` reads as "fill with `*`, to the right, in 8 columns, with 2 decimal places", and gives `****3.14`.

The type changes how the value is written: `x` shows an integer in hexadecimal and `b` in binary. `?` uses debug formatting, which works with tuples, lists, and many other types that `{}` does not know how to show. You will see it a lot.

The `format!` macro takes the same placeholders, but instead of printing, it returns the assembled text as a `String`. It is what you use when the text is the result of a function:

```rust
let name = "Ben";
let greeting = format!("Hello, {name}!");
println!("{greeting} ({} bytes)", greeting.len());
```

`len` counts the **bytes** of the text, not its letters: an accented letter such as `é` takes two. The chapter on slices comes back to this.

There are also `print!`, which does not add a newline at the end, and `eprintln!`, which writes to standard error.

## The compiler as a teacher

The block below has a typo. Press **Compile** and read the whole response before you go on.

```rust,compile_fail
fn main() {
    prinltn!("Hello!");
}
```

The message always has the same anatomy:

```figure error-anatomy
Tap each part of the message.
```

Many errors come with a code, like `E0382`. The command `rustc --explain E0382` shows a long explanation with examples; in the app, that explanation opens with one click on the error card itself, and the most common errors also have a short plain-language summary.

One piece of advice that holds for the whole course: when several errors show up, start with the first one. The ones after it are often a consequence of it and go away together.

Warnings are different from errors. The program compiles and runs, but the compiler suspects something, like a variable that is never read:

```rust,aviso
let answer = 42;
let unused = 0;
println!("{answer}");
```

The warning `` unused variable: `unused` `` does not stop anything, but it almost always points to a real mistake, and it pays to keep warnings at zero. When the unused variable is intentional, the warning itself tells you how to silence it: start the name with `_`.

## Comments

Two slashes start a comment that runs to the end of the line. Block comments go between `/*` and `*/`. Three slashes, `///`, write documentation: `cargo doc` turns these comments into reference pages.

```rust
/// Returns twice `n`.
fn double(n: i32) -> i32 {
    n * 2 // the last expression is the returned value; chapter 3 explains
}

fn main() {
    /* a comment
       over several lines */
    println!("{}", double(21));
}
```

## How the exercises work

Each exercise is an `.rs` file. The **Make it compile** ones start with a deliberate error: read the message, fix it, and the tests run. The **Implement** ones compile, but the functions do not do what they should yet; write their bodies until the tests pass. The **Refactor** ones already work: rewrite the code the way the task asks, without changing the result. In the **Predict** ones, you read a program and say what it does before compiling it.

Tests are functions marked with `#[test]` that call your code and check the result with `assert_eq!(actual, expected)`. When a test fails, the test panel shows both values side by side. Whatever your code prints with `println!` during a test also shows up there, which helps when you are investigating.
