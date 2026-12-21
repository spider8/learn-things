## A value that is one of a few possibilities

A struct says that a value has **this and that**: a name and an email and a login count. An **enum** says that a value is **this or that**: one of a few variants, which you list.

```rust
#[derive(Debug)]
enum Suit {
    Hearts,
    Spades,
    Diamonds,
    Clubs,
}

fn main() {
    let card = Suit::Diamonds;
    println!("{card:?}");
    # let _ = [Suit::Hearts, Suit::Spades, Suit::Clubs];
}
```

So far, it looks like the list of constants from other languages. The difference is that each variant can carry data, each with its own:

```rust,ignore
enum Payment {
    Cash,
    Transfer { email: String },
    Card { last_digits: u16, installments: u8 },
}

let purchases = [
    Payment::Cash,
    Payment::Transfer { email: String::from("ana@example.com") },
    Payment::Card { last_digits: 4242, installments: 3 },
];
```

With structs, this would take three types and a way of saying that a payment is one of them. With the enum, `Payment` is a single type, and the compiler knows that a value of it is exactly one of the three forms, with that form's data and nothing else. There is no such thing as a cash payment with a card number.

## match

To use an enum, you need to know which variant it is. `match` compares a value against a list of patterns and runs the arm of the first one that fits:

```rust,playground
enum Payment {
    Cash,
    Transfer { email: String },
    Card { last_digits: u16, installments: u8 },
}

fn describe(p: &Payment) -> String {
    match p {
        Payment::Cash => String::from("in cash"),
        Payment::Transfer { email } => format!("transfer to {email}"),
        Payment::Card { last_digits, installments: 1 } => format!("card {last_digits}, paid in full"),
        Payment::Card { last_digits, installments } => format!("card {last_digits}, in {installments} installments"),
    }
}

fn main() {
    println!("{}", describe(&Payment::Cash));
    println!("{}", describe(&Payment::Transfer { email: String::from("bea@x.com") }));
    println!("{}", describe(&Payment::Card { last_digits: 4242, installments: 1 }));
    println!("{}", describe(&Payment::Card { last_digits: 1881, installments: 6 }));
}
```

Notice three things. The pattern `Transfer { email }` creates a variable `email` holding the variant's data, ready for the arm to use. A pattern can require a value, like `installments: 1`, and the order of the arms matters: the paid-in-full card comes before the general case. And `match` is an expression, like `if`: every arm returns a `String`, and the whole `match` evaluates to the arm that ran.

A `match` has to cover **every** possibility. Forgetting a variant is a compile error:

```rust,compile_fail,E0004
enum Light {
    Green,
    Yellow,
    Red,
}

fn can_go(l: Light) -> bool {
    match l {
        Light::Green => true,
        Light::Red => false,
    }
}

fn main() {
    println!("{}", can_go(Light::Yellow));
}
```

E0004 says *non-exhaustive patterns: `Light::Yellow` not covered*. This is the big advantage of enums. When someone adds a variant six months from now, every `match` that does not know how to handle it stops compiling, and the compiler lists where. In languages where the variant is a number or a string, the new case falls silently into the `else`.

When the remaining cases do not matter, `_` is the pattern that accepts anything:

```rust
let score = 7;
let grade = match score {
    10 => "excellent",
    7..=9 => "good",
    5 | 6 => "fair",
    _ => "failing",
};
println!("{grade}");
```

`match` works with any value, not just enums: here, a range `7..=9` and two options with `|`. Without the `_`, this one would also be E0004, because an `i32` has many other values.

## Option: a value that might not exist

Rust has no `null`. A value that might be missing is written with an enum from the standard library, which looks like this:

```rust,ignore
enum Option<T> {
    None,
    Some(T),
}
```

The `<T>` means it works for any type: `Option<i32>`, `Option<String>`, `Option<&str>`. `Some` and `None` are used so often that you do not need the `Option::` in front of them. Many library functions return `Option`. A search may find nothing, and taking the first item of an empty list has nothing to return:

```rust
let scores = [7, 9, 4];
let empty: [i32; 0] = [];
println!("{:?}", scores.first());
println!("{:?}", empty.first());
println!("{:?}", "banana".find('n'));
println!("{:?}", "banana".find('z'));
```

What you gain over `null` is that an `Option<i32>` **is not** an `i32`. You cannot use the value without first handling the case where it is missing:

```rust,compile_fail,E0369
let maybe: Option<i32> = Some(5);
let total = maybe + 1;
println!("{total}");
```

E0369 says that `+` does not apply to `Option<i32>`. The bug that in other languages would show up at run time, when the value happened to be null, shows up earlier here. To get to the number, use `match`:

```rust
fn double(maybe: Option<i32>) -> Option<i32> {
    match maybe {
        Some(n) => Some(n * 2),
        None => None,
    }
}

fn main() {
    println!("{:?} {:?}", double(Some(21)), double(None));
}
```

## if let and let else

When only one case matters, a `match` with `_ => ()` is too long. `if let` tests a single pattern:

```rust
let first_letter = "rust".chars().next();
if let Some(letter) = first_letter {
    println!("starts with {letter}");
} else {
    println!("empty text");
}
```

And `let else` does the opposite: it takes the value out of the pattern or leaves the function. It is the way to deal with the bad case right at the start and carry on with the value in hand:

```rust
fn describe_start(values: &[i32]) -> String {
    let Some(first) = values.first() else {
        return String::from("empty list");
    };
    format!("the first one is {first}")
}

fn main() {
    println!("{}", describe_start(&[4, 8]));
    println!("{}", describe_start(&[]));
}
```

The `else` block has to leave, with `return`, `break`, `continue` or a `panic!`: after the `let else`, `first` must exist.

## Option methods

For the most common cases, there are methods that save you from writing the `match`:

```rust
let found: Option<i32> = Some(3);
let missing: Option<i32> = None;
println!("{}", found.unwrap_or(0));       // 3
println!("{}", missing.unwrap_or(0));     // 0, a default value
println!("{}", found.is_some());          // true
println!("{:?}", found.map(|n| n * 10));  // Some(30)
```

`map` takes a *closure*, a short function written in place: `|n| n * 10` takes `n` and returns `n * 10`. Closures get a chapter of their own later on.

And there is `unwrap()`, which takes the value out of the `Some` and panics on `None`. It is useful in examples and tests, when a `None` would be a bug in the program itself. In code that handles outside data, every `unwrap` is a panic waiting for the day the data is missing.

```rust,should_panic
let empty: Vec<i32> = Vec::new();
let largest = empty.iter().max().unwrap();
println!("{largest}");
```
