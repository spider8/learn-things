<h1 align="center">Learn Rust</h1>

<p align="center"><em>Rust with the compiler at your side</em></p>

<p align="center"><strong>English</strong> · <a href="README.pt-BR.md">Português</a></p>

<p align="center">
Short chapters where every example runs on the rustc on your Mac, and 141 exercises graded by tests:<br>
fix a file that doesn't compile, write what is missing, bet on what the compiler will say, or rewrite working code without a forbidden word.<br>
From ownership and borrowing to traits, lifetimes, threads, async and unsafe, with a Cargo playground beside it.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Rust-edition%202024-B7410E?logo=rust&logoColor=white" alt="Rust, edition 2024">
  <img src="https://img.shields.io/badge/Cargo-rustfmt%20%C2%B7%20Clippy-B7410E?logo=rust&logoColor=white" alt="Cargo, rustfmt and Clippy">
  <img src="https://img.shields.io/badge/macOS-26%2B-black?logo=apple" alt="macOS 26+">
  <img src="https://img.shields.io/badge/SwiftUI-Liquid%20Glass-0A84FF?logo=swift&logoColor=white" alt="SwiftUI, Liquid Glass">
</p>

Part of [Learn Things](../../../README.md), ten hands-on programming courses in one macOS app.

![The Try without panicking exercise: the Rust file in the editor, two of its three tests passing with the starter code, and the prompt and hints in the inspector](../../screenshots/rust.png)

## What's inside

- **27 chapters**, from *Hello, compiler* to *Unsafe Rust*: variables, types and expressions, ownership, borrowing, slices, structs, enums and `match`, `Vec`, `String` and `HashMap`, errors with `Result`, modules, generics and traits, the traits of the standard library in practice, lifetimes, closures and iterators, `Box`, `Rc` and `Weak`, interior mutability, threads, writing tests, a cumulative review, practical projects, files and JSON, trait objects, `async`/`await` and Tokio, macros and `unsafe`.
- **229 Rust blocks** in the chapters. 167 have **Run**, 52 fail to compile on purpose and have **Compile**, and 10 are only for reading.
- **50 figures** that you play step by step, drag or type into, at least one in every chapter, and 12 still drawings of the stack and the heap.
- **141 exercises** of four kinds: 32 **Make it compile**, 60 **Implement**, 36 **Predict** and 13 **Refactor**. The 105 that are graded by tests have 452 tests between them.
- **Playground:** a project of one or more files, run with rustc or Cargo, in Debug or Release, with standard input, rustfmt and Clippy. It opens any chapter example and comes with 24 experiments, 7 of them Cargo projects.
- **75 compiler errors explained** in plain words, next to rustc's own message: 46 by their code, from E0004 to E0765, with the `rustc --explain` text a click away, and 29 that rustc gives without a code, such as a missing semicolon or a curly quote.

The course looks for `rustc` in `$CARGO_HOME/bin`, `~/.cargo/bin`, `/opt/homebrew/bin` and `/usr/local/bin`, and compiles with edition 2024. Without it, the chapters can still be read, and the Overview shows the rustup command, **Copy the Command**, **Official Installer** and **Look Again**. Exercises and examples run offline; a Cargo project in the Playground needs a connection only to download its dependencies, such as Serde.

## Chapters

Each chapter is a reading in a narrow column, with the chapter's exercises listed at the end. **Run** compiles the block with rustc and shows what it printed below it, with the compile and run times. **Compile** shows the error a block was written to produce, which is what the paragraph around it is about. Blocks that panic or warn on purpose say so before they run. A block without `fn main` runs as the body of one, and the line numbers in its errors are the block's own. The button at the right of each block copies it to the Playground, to change it freely.

The figures show what the text explains while it happens. You step through a program and see which variable owns each block on the heap, press `push` and count when a `Vec` moves, drag the ends of a slice, pull an iterator item by item, interleave two threads until an update is lost, or look at what an `async fn` keeps while it waits.

In nine chapters, from *Ownership* to *Cumulative review*, still drawings show the stack and the heap at each step, before and after side by side: each function's frame, pointers as arrows, `len` and `cap`, the variable that lost ownership struck out as *moved*, and a block already given back marked *freed*, with a red dashed border.

![The Vec section of the chapter Vec, String and HashMap: a figure after the fifth push, with len 5 and cap 8, the old block given back, the four items copied to the new one, and the writes each push cost](../../screenshots/courses/rust/memory.png)

## Exercises

Each exercise is one `.rs` file, with the prompt, the hints and a link back to its chapter in the inspector. **Run Tests** (⌘↩) has rustc compile your file together with the exercise's test module, which is added below your code so the line numbers in every error match the editor. Each test then runs in its own process, with a 3-second limit, so an endless loop fails only the test it is in. When the file doesn't compile, no test runs and the panel lists rustc's errors in order, each with a link to its line. When a test fails, the panel shows the value it expected, the one your code returned, the panic with its line in your file, and what your `println!` printed.

![The Oven time exercise run with its starter code: the test for a pie past its time panics because the u32 subtraction overflows](../../screenshots/courses/rust/failing-test.png)

Hints open one at a time. **See the Solution** asks for confirmation the first time, then shows the reference solution, which you can **Load in Editor** or check against your code. **Restore Starter Code** puts the file back as it began, and **Open in Playground** takes a copy of the code there, where you can run its `main` and see what it prints. On a Mac with Apple Intelligence, **Explain** next to a compiler error or a failed test asks the on-device model what went wrong, without showing it the solution.

| # | Chapter | Make it compile | Implement | Predict | Refactor | Figures and drawings |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | Hello, compiler | 1 | 1 | 1 | 0 | 2 |
| 2 | Variables and mutability | 3 | 0 | 1 | 0 | 1 |
| 3 | Types, functions and expressions | 1 | 4 | 2 | 1 | 3 |
| 4 | Control flow | 1 | 3 | 2 | 1 | 2 |
| 5 | Ownership | 1 | 1 | 4 | 0 | 5 |
| 6 | References and borrowing | 3 | 0 | 1 | 1 | 3 |
| 7 | Slices | 1 | 2 | 2 | 1 | 3 |
| 8 | Structs and methods | 1 | 2 | 1 | 0 | 2 |
| 9 | Enums and match | 2 | 3 | 2 | 1 | 2 |
| 10 | Vec, String and HashMap | 0 | 3 | 2 | 2 | 2 |
| 11 | Errors with Result | 2 | 3 | 2 | 1 | 1 |
| 12 | Modules and visibility | 1 | 1 | 1 | 0 | 1 |
| 13 | Generics and traits | 2 | 2 | 1 | 1 | 2 |
| 14 | Traits in practice | 2 | 1 | 1 | 0 | 2 |
| 15 | Lifetimes | 2 | 1 | 1 | 0 | 3 |
| 16 | Closures and iterators | 1 | 3 | 1 | 2 | 2 |
| 17 | Box, Rc and Weak | 1 | 2 | 3 | 0 | 3 |
| 18 | Interior mutability | 0 | 2 | 1 | 1 | 2 |
| 19 | Threads and communication | 2 | 4 | 1 | 0 | 5 |
| 20 | Writing tests | 0 | 5 | 1 | 0 | 2 |
| 21 | Cumulative review | 0 | 4 | 0 | 0 | 2 |
| 22 | Practical projects | 0 | 5 | 0 | 0 | 3 |
| 23 | Files, JSON and tooling | 1 | 2 | 1 | 1 | 2 |
| 24 | Trait objects | 1 | 1 | 1 | 0 | 1 |
| 25 | Async/await and Tokio | 1 | 2 | 1 | 0 | 4 |
| 26 | Macros | 1 | 1 | 1 | 0 | 1 |
| 27 | Unsafe Rust | 1 | 2 | 1 | 0 | 1 |

In *Writing tests* the roles flip: you write the assertions, and they have to pass on the correct function and fail on each broken version of it. *Practical projects* has five larger ones: a calculator with operator precedence, a bank with integer cents and atomic transfers, a text analyzer, a task manager that saves to text and reads it back, and a processor that splits work across threads.

### Make it compile

The file starts out broken, and the compiler's message is where you begin. Each error shows rustc's text as it would in Terminal and a link to its line. When it is one of the 75 the course explains, a short explanation in plain words sits right below it, and for an error with a code the **rustc --explain** link opens the compiler's long text.

![The Looking and changing at the same time exercise with its starter code: error E0502, a reference into the list is still alive when push changes it, with the explanation below](../../screenshots/courses/rust/make-it-compile.png)

### Predict

The program is read-only. You pick one of the answers (it compiles and prints this, it doesn't compile with that error, it panics) and **Answer** (⌘↩). The app then marks your answer and the right one, explains why, and compiles the program for real: under **What rustc did** is the output, the panic or the error exactly as rustc gave it. Predictions also come back in the daily review of Learn Things, answered on the review page with the keys 1 to 4.

![The Tuples that copy and tuples that move prediction, answered wrong: the right answer is E0382, and rustc's error sits next to the explanation](../../screenshots/courses/rust/predict.png)

### Refactor

The code already works and the tests already pass; the exercise forbids a word, such as `clone`, `collect`, `for` or `len`. The inspector lists the forbidden words with the reason for each, and a file that still uses one is turned away before it compiles, with the line of each use. Comments and string literals don't count.

![The Borrow instead of copying exercise with its starter code, rejected: three lines still call clone](../../screenshots/courses/rust/refactor.png)

## Playground

The Playground is a Rust project of your own, saved between launches. A menu in its header picks the engine, rustc or Cargo, and the profile: Debug, where integer overflow panics, or Release, with optimizations, for timing comparisons. The tab bar adds `.rs` modules (loaded with `mod name;`) and, with Cargo, edits `Cargo.toml`; **Format** runs rustfmt on the open file, **Clippy** runs `cargo clippy` on the project, and **Export Cargo…** saves it as a standalone Cargo folder. The **Input (stdin)** tab feeds standard input. **Run** (⌘↩) builds and runs; **Run Tests** (⇧⌘↩) runs `rustc --test` or `cargo test`, and a file whose first line is `// rustc --test` is compiled as a test suite. A run stops after 5 seconds.

![The Playground running its first experiment, Hello, world, with the output below the editor and the experiments by category in the inspector](../../screenshots/courses/rust/playground.png)

The inspector opens any of the 28 chapter examples or of the 24 experiments, which can be filtered by category:

| Category | Experiments |
| --- | --- |
| Basics & stdin | Hello, world · Reading lines from stdin · Calculator via stdin · A loop with a value · Move and borrow · A panic at run time |
| Memory & allocation | Sizes, alignment & niche · Field order and padding · Vec growth & reallocations · String, &str and Cow\<str\> · Box, Rc and Arc in memory |
| Compare implementations | Vec::new vs with_capacity · Lookup: Vec vs HashSet vs BTreeSet · Lazy iterator vs collect · Building text: format! vs push_str · Cloning vs borrowing &str |
| Multi-file & Cargo | Multi-file modules · Library & tests with Cargo · Stdin report with Cargo |
| Practical projects | Terminal calculator · Banking system · Text analyzer · Task manager · Parallel file processor |

## How it's checked

The package tests run every piece of the course through the real rustc, in English and in Portuguese:

```bash
swift test --filter RustCoreTests
```

- every exercise's solution passes all its tests, and its starter code doesn't: an **Implement** compiles and fails, a **Make it compile** doesn't compile and its first error is the code the exercise names (and any hint that says "E0xxx says…" names an error rustc really gives), a **Refactor** starts with a forbidden word;
- 277 wrong but plausible answers per language, for 105 exercises, each fail at least one test or are rejected, with the same file names in both languages;
- 36 right answers written differently from the solution, for 23 exercises, are accepted;
- the right answer to every **Predict** is what rustc does with the program: the same error code, the same output or a panic;
- every chapter example does what its tag says (runs cleanly, fails with the error code it names, panics, or warns), and an error on line N of a block is reported on line N;
- the figures say what rustc does: the tests build the same programs and compare the sizes, the counts, the errors and the output;
- each explanation of an error without a code is provoked in the installed rustc, so a message that changes its words is noticed;
- every playground experiment runs cleanly, and every `Cargo.toml` in them is the course's default manifest;
- the runner stops an endless program and an endless test, feeds standard input, reads `assert_eq!` failures and panics, and runs multi-file projects, Cargo, rustfmt and Clippy.

The tests shared by the Rust, Go and Shell courses (`swift test --filter CodeCoursesTests`) check that both languages have the same chapters, sections, examples, exercises, tests and hints, with no sentence left over from the other language, that every memory drawing parses and that every chapter heading is second-level. Without rustc, the tests that need it are skipped. The course has no scripts of its own under `tools/`.

## How it's built

The screens are the ones the three programming courses share, in [CodeUI](../../../Sources/CodeUI), over the model and process runner in [CodeCore](../../../Sources/CodeCore). What is Rust's own is in [RustCore](../../../Sources/RustCore): finding rustc and Cargo, compiling and running tests, examples and Playground projects, reading rustc's JSON diagnostics and libtest's output, the error glossary and the syntax highlighting. [RustUI](../../../Sources/RustUI) has the course's texts and the multi-file Playground. The content is in [Resources/rust](../../../Resources/rust), once per language with the same ids: chapters in Markdown, one folder per exercise (prompt, starter, solution, tests), the Playground projects and the error glossary.

Chapter code blocks use mdBook's tags: `rust` runs, `rust,compile_fail,E0382` must fail with that error, `rust,should_panic` panics, `rust,ignore` is only shown, `rust,playground` also lists the example in the Playground, and `rust,aviso` must compile with a warning. A `figure` block names one of the figures in [RustUI/Figures](../../../Sources/RustUI/Figures), and a `memoria` block becomes a drawing:

```
main
  name: -> a  len 6, cap 6
heap
  a: [F e r r i s]
```
