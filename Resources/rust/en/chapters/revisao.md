## One station per line

You receive readings like `Sol,12` and `Moon,-3`. A station can appear several times. The final report needs totals by name in alphabetical order or the number of the first invalid line. Before writing code, decide which parts of the data must stay alive.

The exercises here are independent. Each revisits one decision in the same report. Try each without hints before comparing your solution with the reference.

## Where does the borrow end?

The input already contains the name. While it lives we can use a slice. `split_once` finds the first comma and returns both sides in an `Option`. `trim` also returns a slice.

```rust
fn main() {
    let input = String::from("Sol,12");
    let (name, raw) = input.split_once(',').unwrap();
    println!("{name} => {raw}");
}
```

```memoria
main
  input: -> a  String
  name: -> a[0]  len 3
  raw: -> a[4]  len 2
heap
  a: [S o l , 1 2]
```

Try inserting `drop(input);` before `println!`. What does E0505 protect? If the report must outlive its input, use `String` keys and copy a name when storing it.

## The first error matters

The `unwrap` above relies on a known constant. Incoming data can contain missing fields, bad numbers or extra commas. Name the failures and decide which takes precedence.

```rust
#[derive(Debug)]
enum Error { MissingComma, EmptyName, Number }

fn read(line: &str) -> Result<(&str, i32), Error> {
    let (name, raw) = line.split_once(',').ok_or(Error::MissingComma)?;
    let name = name.trim();
    if name.is_empty() {
        return Err(Error::EmptyName);
    }
    let value = raw.trim().parse().map_err(|_| Error::Number)?;
    Ok((name, value))
}

fn main() {
    for line in ["Sol,12", " ,x", "Moon,1,2", "Sol"] {
        println!("{:?}", read(line));
    }
}
```

The second input breaks two rules. We check the name first, so it yields `EmptyName`. The order of the checks is a decision, and whoever reads the error message notices it. Change the line and see where it stops:

```figure line-to-record
Each line stops at the first rule it breaks.
```

Now imagine a sequence of lines. In `lines().enumerate()` indexing starts at zero. Calculate the visible line number before skipping blank lines.

## Group and order

A `HashMap` groups repeated keys, but iteration order can vary. One option is to collect pairs into a vector and sort them once, at the end. Another is `BTreeMap`, which always keeps its keys in order.

The two pay for the order at different moments. `BTreeMap` looks for the key's place on every reading, going down a tree: in one measurement, that took about 13 comparisons per line with a thousand stations and 30 with a million. `HashMap` finds the key almost directly, and the bill for sorting comes only once. For a report that comes out at the end, either works. When someone reads the list in order while it changes, or wants just a range of names (`range`), `BTreeMap` is the choice. Compare the output for two different orders of the same readings.

```rust
use std::collections::BTreeMap;

fn main() {
    let mut totals = BTreeMap::new();
    for (name, n) in [("Sol", 12), ("Moon", -3), ("Sol", 8)] {
        *totals.entry(name).or_insert(0_i64) += i64::from(n);
    }
    for (name, total) in totals {
        println!("{name}={total}");
    }
}
```

For a test, choose at least two stations in reverse order, a repeated name and a negative reading. What bug could slip through with just one station?

## A final review

In the last exercise, combine parsing, validation and addition in one function. Put your solution in the Playground and add `// rustc --test` on the first line. Write one test to catch a skipped invalid line and another to detect addition done in `i32`. Check that each fails when you introduce the corresponding defect.

As you review, explain each type choice. Who owns the memory for each name? Where does the error acquire the line number? What determines output order? When you can change one decision and predict which tests it affects, you can take that reasoning to a Cargo project.
