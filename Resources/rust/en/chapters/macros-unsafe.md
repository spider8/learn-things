## Declarative macros (`macro_rules!`)

While functions take values of fixed types, a **macro** transforms source code before type checking. That allows variable numbers of arguments (like `vec![]` and `println!`) or eliminating repetitive boilerplate.

```rust,playground
macro_rules! map {
    ( $( $key:expr => $val:expr ),* $(,)? ) => {{
        let mut m = std::collections::HashMap::new();
        $( m.insert($key, $val); )*
        m
    }};
}

fn main() {
    let scores = map! {
        "Ana" => 9,
        "Bea" => 10,
    };
    println!("Ana={}, total={}", scores["Ana"], scores.len());
}
```

To the left of `=>` there is a **pattern**, and to the right the **code** that takes the place of the call. `$( … ),*` means "this, repeated, with a comma in between". Change the number of pairs and see what the macro writes:

```figure macro-expansion
The macro matches the call against the pattern and copies the body once per repetition.
```

The last option in the figure shows why a Rust macro is not text pasted in. `double!(1 + 2)` captures `1 + 2` as a whole **expression** and multiplies it by 2, which gives 6. A C macro, which pastes text, would produce `1 + 2 * 2`, which gives 5.

Each capture uses a fragment specifier: `$x:expr` (expression), `$n:ident` (identifier), `$t:ty` (type) or `$tok:tt` (token tree). Declarative macros are **hygienic**: a local binding created inside a macro (such as `m` above) never collides with a caller variable of the same name. Hygiene covers local variables; a function or type declared by the macro is visible under the name it wrote.

## When the macro doesn't do what you wanted

A macro can have several rules, separated by `;`. The compiler tries them from top to bottom and keeps the first one that matches, so the most specific goes first. That is how you write a macro that calls itself: one rule for the case that ends, another for the one that goes on.

```rust
macro_rules! sum {
    ($only:expr) => { $only };
    ($first:expr, $($rest:expr),+) => { $first + sum!($($rest),+) };
}

fn main() {
    println!("{}", sum!(1, 2, 3)); // becomes 1 + (2 + 3)
}
```

Without the first rule, the final call `sum!(3)` would match nothing, and the error would be *unexpected end of macro invocation*.

That search has a limit. Once a `$x:expr` starts reading, it goes to the end of the expression or fails on the spot: the compiler doesn't go back to try the rule below. If a rule starts with a fixed word, such as `(empty)`, put it before the one that starts with `$x:expr`.

To see the generated code, use `cargo expand`, a tool you install separately. It prints your program with every macro already replaced, and the mistake is nearly always plain to see. And if the macro will be used in another crate, write your crate's names with `$crate::` in front, as in `$crate::Map`: without it they would be looked up in the caller's crate.

## Derive and procedural macros

For complex code generation on structs and enums (such as `#[derive(Serialize)]`), Rust also supports **procedural macros**, written in a separate crate with `proc-macro = true` in `Cargo.toml`.

> Reach for functions, generics and traits whenever they fit. Save macros for variable arity or syntax that functions cannot express.
