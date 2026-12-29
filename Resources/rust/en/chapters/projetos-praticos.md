## Five end-to-end projects

Practicing syntax in isolated drills is the first step. Building complete programs means combining type design, error modeling, collections, modules and tests in one place.

In this chapter you build the testable core of five practical projects. In the **Playground**, the **Practical projects** category includes each one as a complete multi-file Cargo project with `lib.rs`, `main.rs` and unit tests, ready to run, modify and export to your terminal. Four of them come with data in the **Input (stdin)** tab; the Parallel file processor doesn't read input, because it creates its own files.

## 1. Terminal calculator

A reliable calculator separates reading text from evaluating math. First we break the input into tokens: numbers, operators (`+`, `-`, `*`, `/`) and parentheses. Then we apply standard precedence: multiplication and division before addition and subtraction, honoring parentheses and unary minus.

```rust,playground
#[derive(Debug, PartialEq)]
enum Token { Num(f64), Plus, Minus, Star, Slash, LParen, RParen }

fn tokenize(input: &str) -> Result<Vec<Token>, String> {
    let mut out = Vec::new();
    let bytes = input.as_bytes();
    let mut i = 0;
    while i < bytes.len() {
        match bytes[i] {
            b' ' | b'\t' => i += 1,
            b'+' => { out.push(Token::Plus); i += 1; }
            b'-' => { out.push(Token::Minus); i += 1; }
            b'*' => { out.push(Token::Star); i += 1; }
            b'/' => { out.push(Token::Slash); i += 1; }
            b'(' => { out.push(Token::LParen); i += 1; }
            b')' => { out.push(Token::RParen); i += 1; }
            b'0'..=b'9' | b'.' => {
                let start = i;
                while i < bytes.len() && (bytes[i].is_ascii_digit() || bytes[i] == b'.') {
                    i += 1;
                }
                let n: f64 = input[start..i].parse().map_err(|_| "invalid number".to_string())?;
                out.push(Token::Num(n));
            }
            _ => return Err(format!("unexpected input: {}", input[i..].chars().next().unwrap())),
        }
    }
    Ok(out)
}

fn main() {
    println!("{:?}", tokenize("(2 + 3) * 4.5"));
}
```

The loop walks byte by byte, and only moves past ASCII bytes. That way `i` is always at the start of a character, and `input[i..]` never cuts a letter in half when building the error.

In the evaluation, each level of precedence gets a function. `expression` handles `+` and `-`, `term` handles `*` and `/`, and `factor` reads a number or a parenthesis. Each one asks the function below for its two sides, and that alone is what makes `2 + 3 * 4` come out as 14: when `expression` asks for what follows the `+`, `term` returns `3 * 4` already done.

Operators of the same precedence group from left to right: `10 - 3 - 2` is `(10 - 3) - 2`, that is, 5. A function that reads the first term and calls itself for the rest computes `10 - (3 - 2)`, which is 9; a loop that accumulates the result gets it right.

```figure expression-eval
Each function handles one level of precedence.
```

Keeping lexing separate from evaluation makes tests much clearer: a division by zero is never confused with an unclosed parenthesis.

## 2. Banking system

In financial code, floating point (`f64`) accumulates rounding errors. Ten cents has no exact form in binary, just as a third has none in decimal: adding `0.1` ten times gives `0.9999999999999999`, and comparing that total with `1.0` gives false. We store balances and transfers as integer cents (`i64`) and validate every rule before mutating any account: strictly positive amounts, existing accounts, distinct source and destination, and sufficient balance.

```rust
use std::collections::BTreeMap;

#[derive(Debug, PartialEq, Eq)]
enum Entry { Deposit(i64), Withdraw(i64), Transfer { from: String, to: String, amount: i64 } }

fn main() {
    let mut balances = BTreeMap::from([("Ana".to_string(), 10_000_i64), ("Bea".to_string(), 2_500)]);
    let (from, to, amount) = ("Ana", "Bea", 3_000);
    let allowed = amount > 0
        && from != to
        && balances.contains_key(to)
        && balances.get(from).is_some_and(|&balance| balance >= amount);
    if allowed {
        *balances.get_mut(from).unwrap() -= amount;
        *balances.get_mut(to).unwrap() += amount;
    }
    let ledger = [
        Entry::Deposit(10_000),
        Entry::Withdraw(500),
        Entry::Transfer { from: from.into(), to: to.into(), amount },
    ];
    println!("{balances:?} | {ledger:?}");
}
```

The example checks both accounts before debiting the source: if the destination is missing, no balance changes. Checking everything before touching anything is what makes the transfer happen whole or not at all:

```figure atomic-transfer
Check everything before touching any balance.
```

The `unwrap` calls cannot fail, because `allowed` already made sure both exist. The exercise adds one more check, for a credit that would go past the largest `i64`.

## 3. Text analyzer

Counting words in real text calls for proper Unicode handling: accented letters like `É` and `é` should fold together with `to_lowercase()` rather than `to_ascii_lowercase()`, and outer punctuation should be stripped before counting.

```rust
use std::collections::HashMap;

fn main() {
    let text = "Café, café! Éclair and café.";
    let mut freq: HashMap<String, usize> = HashMap::new();
    for raw in text.split_whitespace() {
        let clean: String = raw
            .trim_matches(|c: char| !c.is_alphanumeric())
            .to_lowercase();
        if !clean.is_empty() {
            *freq.entry(clean).or_insert(0) += 1;
        }
    }
    let mut ranking: Vec<_> = freq.into_iter().collect();
    ranking.sort_by(|a, b| b.1.cmp(&a.1).then_with(|| a.0.cmp(&b.0)));
    println!("{ranking:?}");
}
```

Sorting by descending frequency with alphabetical tie-breaking (`then_with`) keeps output deterministic across runs.

## 4. Task manager

A useful task manager survives restarts. Instead of inventing a brittle binary format, a simple line-based format, one task per line with `|` separators, is human-readable, easy to debug and straightforward to round-trip test.

```rust
#[derive(Debug, PartialEq, Eq)]
struct Task { id: u32, done: bool, title: String }

fn serialize(t: &Task) -> String {
    format!("{}|{}|{}", t.id, if t.done { "x" } else { " " }, t.title)
}

fn main() {
    let t = Task { id: 1, done: true, title: "Write tests".into() };
    println!("{}", serialize(&t));
}
```

Keeping the next ID strictly increasing even after deletions prevents accidentally reusing an old identifier. This format does not store the next ID: on import it restarts from the highest one in the file plus one, so the ID of a last task removed before saving gets used again. If that matters, write the counter on a line of its own.

## 5. Parallel file processor

When inspecting several independent files, splitting the workload into batches across threads cuts wall-clock time on multi-core machines. With `thread::spawn` and `JoinHandle`, each worker returns its own partial summary without contending on a `Mutex` for every line.

```rust
use std::thread;

fn main() {
    let files = [("a.txt", "one two\nthree"), ("b.txt", "four five six"), ("c.txt", "seven")];
    let per_batch = files.len().div_ceil(2); // two batches at most
    let mut handles = Vec::new();
    for batch in files.chunks(per_batch) {
        let batch = batch.to_vec();
        handles.push(thread::spawn(move || {
            let mut partial = Vec::new();
            for (name, content) in batch {
                partial.push((name, content.split_whitespace().count()));
            }
            partial
        }));
    }
    let mut totals: Vec<_> = handles.into_iter().flat_map(|h| h.join().unwrap()).collect();
    totals.sort_by_key(|(name, _)| *name);
    println!("{totals:?}");
}
```

Notice the pattern: each thread gets a batch of its own, and only at the end do we collect and sort the final report.

The batch size is the division rounded **up**, because rounding down would leave files behind. The rounding has a surprising effect: sometimes you get fewer batches than the threads you asked for.

```figure chunks-to-threads
Batches of `ceil(files / threads)`: sometimes a thread is left over.
```

That is not a mistake, and an empty list needs care: `chunks(0)` panics, so deal with zero files before dividing.
