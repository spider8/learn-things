## Organizing and hiding

A small program fits in one file and a handful of functions. As it grows, two things start to be missing: grouping what deals with the same subject, and hiding the details the rest of the program should not touch. **Modules** do both.

A module is a namespace. You open one with `mod`, and you reach what is inside with `::`, as in `String::from` or `std::collections::HashMap`:

```rust
mod kitchen {
    pub fn prepare(dish: &str) -> String {
        format!("{} seasoned and ready", wash(dish))
    }

    fn wash(ingredient: &str) -> String {
        format!("{ingredient} washed")
    }
}

fn main() {
    println!("{}", kitchen::prepare("rice"));
}
```

## Everything starts private

Notice the `pub` before `prepare`. In Rust, everything declared in a module is **private**: only the module itself and the modules inside it can see it. `pub` makes the item public. `wash` has no `pub` and is a detail of the kitchen; `main` cannot call it:

```rust,compile_fail,E0603
mod kitchen {
    pub fn prepare(dish: &str) -> String {
        format!("{} seasoned and ready", wash(dish))
    }

    fn wash(ingredient: &str) -> String {
        format!("{ingredient} washed")
    }
}

fn main() {
    println!("{}", kitchen::wash("beans"));
}
```

Between the two extremes there is `pub(crate)`: visible in the whole program and nowhere else. In a program of its own it changes almost nothing, but in a library it is the difference between what your other parts use and what you promise to whoever installs it.

Starting private is deliberate. Whatever is public becomes a promise: other parts of the program come to depend on it, and changing it breaks all of them. Whatever is private can be rewritten freely, because nothing outside uses it.

## Paths

A module can have other modules inside it. The path to an item starts from one of these places:

- `crate::`, the root of the program (the main file);
- `self::`, the current module;
- `super::`, the parent module;
- or the name of a module visible from there, as in `kitchen::prepare`.

```rust,playground
mod restaurant {
    pub fn open() -> String {
        format!("{}, {}", kitchen::light(), self::dining_room::set_up())
    }

    fn name() -> &'static str {
        "Ana's Place"
    }

    mod kitchen {
        pub fn light() -> String {
            String::from("stove lit")
        }
    }

    pub mod dining_room {
        pub fn set_up() -> String {
            format!("dining room at {} set up", super::name())
        }

        pub fn tables() -> u32 {
            12
        }
    }
}

fn main() {
    println!("{}", restaurant::open());
    println!("{} tables", crate::restaurant::dining_room::tables());
}
```

`dining_room` sees `name` even though it is private, because it is inside `restaurant`: private means "of this module and the ones inside it". For `main` to reach `tables`, both steps of the path have to be public, the `pub mod dining_room` and the `pub fn tables`. `light` has a `pub` too, but it is behind `kitchen`, which does not.

```figure module-tree
Pick where you look from: what you can see, and the path to it.
```

`&'static str` is the type of a text in quotes; the chapter *Lifetimes* explains the `'static`.

## use

Writing the whole path every time gets tiring. `use` brings a name into the current scope:

```rust
use std::collections::HashMap;
use std::fmt::Write as _;

mod measures {
    pub mod length {
        pub fn cm_to_inches(cm: f64) -> f64 {
            cm / 2.54
        }
    }
}

use measures::length;

fn main() {
    let mut sizes = HashMap::new();
    sizes.insert("screen", length::cm_to_inches(33.0));

    let mut text = String::new();
    write!(text, "{:.1} inches", sizes["screen"]).unwrap();
    println!("{text}");
}
```

For functions, the convention is to bring in the module, as in the example: `length::cm_to_inches(…)` makes it clear where the function comes from. A `use` of the function itself compiles too. For types, like `HashMap`, you bring in the type itself. `as` gives what you brought in another name; `as _` brings in a trait only to use its methods, without taking up a name (`write!` on a `String` needs the `Write` trait, and traits are the next chapter). Several items from the same place fit in a single `use`: `use std::collections::{HashMap, HashSet};`.

A `use` is private too: the short name only holds in the module where it was written. With `pub use`, the name also holds for those outside, as if the item had been born there. That is how a library organizes its code in many modules and shows its users a short path:

```rust
mod store {
    mod stock {
        pub fn total() -> u32 {
            42
        }
    }

    pub use stock::total;   // from outside, it is store::total
}

fn main() {
    println!("{}", store::total());
}
```

## Structs with private fields

`pub` on a struct makes the type public, but each field stays private until it gets its own. This is how a type guarantees a rule: if nobody outside touches the field, only the module's methods decide what it holds.

```rust,compile_fail,E0616
mod bank {
    pub struct Account {
        pub holder: String,
        balance: i64,
    }

    impl Account {
        pub fn open(holder: &str) -> Account {
            Account { holder: holder.to_string(), balance: 0 }
        }

        pub fn deposit(&mut self, amount: i64) {
            if amount > 0 {
                self.balance += amount;
            }
        }

        pub fn balance(&self) -> i64 {
            self.balance
        }
    }
}

fn main() {
    let mut account = bank::Account::open("Ana");
    account.deposit(500);
    println!("{}: {}", account.holder, account.balance);
}
```

`balance` only changes through `deposit`, which rejects negative amounts, so no account goes negative from a deposit. To read it, there is the `balance()` method: change `account.balance` to `account.balance()` and the program compiles. For the same reason, outside the module you cannot create an `Account` by writing out its fields: you have no access to `balance`, and the way in is the `open` function.

With an enum it is the opposite: a `pub enum` has all its variants public, because an enum with hidden variants could not be used in a `match`.

## Modules in files

In a real project, each module usually lives in its own file. The declaration `mod kitchen;`, with a semicolon instead of braces, tells the compiler to look for its contents in `kitchen.rs`, next to the file that declared it, or in `kitchen/mod.rs`:

```rust,ignore
// src/main.rs
mod kitchen;

fn main() {
    println!("{}", kitchen::prepare("rice"));
}

// src/kitchen.rs
mod oven;

pub fn prepare(dish: &str) -> String {
    oven::bake(dish)
}

// src/kitchen/oven.rs
pub fn bake(dish: &str) -> String {
    format!("baked {dish}")
}
```

The folders follow the tree of modules. The ones `kitchen` declares live in a folder with its name:

```pastas
restaurant/
  Cargo.toml
  src/
    main.rs        mod kitchen;
    kitchen.rs     mod oven;
    kitchen/
      oven.rs      pub fn bake
```

This is where beginners slip most often: treating `mod` as an `import`. `mod kitchen;` **puts** the file in the tree, and that happens only once, in the module above it. Whoever needs it elsewhere writes `use crate::kitchen;` or the whole path.

Writing `mod kitchen;` again in another file looks for a second file, in the place that corresponds to that one, and usually gives E0583, *file not found for module*.

The opposite mistake is quieter. A file that no `mod` declares is not part of the program: the compiler does not even open it, and an error inside it does not show up. If you created the file and the function "does not exist", the `mod` is missing.

Projects like this are created and built with **Cargo**, the tool that comes with Rust: `cargo new name` creates the folder with `Cargo.toml` and `src/main.rs`, and `cargo run` compiles and runs it. `Cargo.toml` lists the dependencies, libraries downloaded from [crates.io](https://crates.io). Three words get mixed up here. A *module* is a piece of the tree. A *crate* is a whole tree, which the compiler reads at once and turns into a program or a library. A *package* is what a `Cargo.toml` describes, with one crate or more. The exercises in this app are a single file, compiled directly by rustc, so the modules here are all written with braces.

## Summary

- `mod name { … }` groups items; `name::item` reaches them.
- Everything starts private: visible in its own module and the ones inside it. `pub` opens it up.
- Paths start from `crate::`, `self::`, `super::` or a visible name.
- `use` brings a name into scope; `as` renames it.
- Struct fields are private even in a `pub struct`, which lets the methods guarantee the type's rules. The variants of a `pub enum` are all public.
