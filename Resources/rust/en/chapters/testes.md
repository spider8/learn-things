## Start with a question

A mailbox can hold at most 10 messages. Should it accept a new one when it already holds 9? What about 10? Swapping `<` for `<=` changes the second answer. A useful test exposes that difference.

Write down the rule first. Choose an input that separates the two behaviors and work out the expected answer independently of the function. Then write the test.

## Your first test

Run the block below. The first line tells the app to compile with `rustc --test`. Rust builds a program that finds functions marked with `#[test]` and reports their results. The directive also works in the Playground.

```rust,playground
// rustc --test
fn accepts(used: usize, capacity: usize) -> bool {
    used < capacity
}

#[test]
fn last_slot() {
    assert!(accepts(9, 10));
}

#[test]
fn full() {
    assert!(!accepts(10, 10));
}
```

What `rustc --test` does is replace the program's `main` with one of its own, which calls each marked function. A test passes if the function finishes without panicking, and that is all: `assert!` is a macro that panics when the condition is false.

Each test runs on its own thread, several at the same time. Two tests that write to the same file get in each other's way, and none of them can count on what another one did before.

Open it in the Playground. Change `<` to `<=` and run it again. Only `full` should fail. Read the name, line and failed expression. Restore the comparison and add a case for a zero-capacity mailbox.

## What an assertion observes

`assert!` takes a condition. `assert_eq!` compares two values and shows both when they differ. We put the actual value on the left and the expected value on the right. In the failure message, `left` is what the code produced and `right` is what was expected. `assert_ne!` checks that values differ.

An operation can return the right answer while leaving the object in the wrong state. When removing the last item, check both the return value and what remains.

```rust
// rustc --test
#[test]
fn take_last() {
    let mut queue = vec![4, 8];
    let last = queue.pop();
    assert_eq!(last, Some(8));
    assert_eq!(queue, [4]);
}
```

```memoria
--- vec![4, 8]
take_last
  queue: -> a  len 2
heap
  a: [4 8]
--- pop()
take_last
  queue: -> a  len 1
  last: Some(8)
heap
  a: [4 ·]
```

The dot marks space outside the current length. `pop` reduces the length and preserves capacity. A behavior test only needs to check what the operation promises.

## Unit tests in a module

`#[cfg(test)]` includes the module when the compiler builds the test suite. The child module can call private functions in its parent using `use super::*;`. Keep setup data inside each test, since they run together and in any order.

```rust
// rustc --test
fn port(s: &str) -> Result<u16, &'static str> {
    s.parse::<u16>().map_err(|_| "invalid")
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn limits() {
        for (input, expected) in [("0", Ok(0)), ("65535", Ok(65535)), ("65536", Err("invalid"))] {
            assert_eq!(port(input), expected, "input = {input}");
        }
    }

    #[test]
    fn empty() {
        assert_eq!(port(""), Err("invalid"));
    }
}
```

## Expected errors

When the contract promises `Err`, compare the error variant directly. Reserve `#[should_panic]` for a panic required by the contract. The substring in `expected` helps prevent an unrelated panic from passing the test by accident.

```rust
// rustc --test
#[test]
#[should_panic(expected = "empty queue")]
fn missing_item() {
    let mut queue: Vec<u8> = Vec::new();
    queue.pop().expect("empty queue");
}
```

## Test the test

Imagine the capacity function always returned `true`. Which test would notice? What if it refused a mailbox with eight messages? A test only sees the inputs it uses. Choose yours and see which wrong versions get away:

```figure boundary-mutants
Pick the test inputs and see which wrong versions slip through.
```

Comparison mistakes live at the **boundary**, the point where the answer changes. Ten inputs in the middle of the range give the same answer in every version. One on each side of the boundary is worth more than all ten.

There is one mistake no input can fix: working out the expected value with the function itself, as in `assert_eq!(accepts(9, 10), accepts(9, 10))`. Both sides are wrong together, and the test never fails. The expected value is one you write, from the rule.

In the exercises, the function passed as an argument may contain one of these mistakes. The type `fn(usize, usize) -> bool` accepts a function with two inputs and a Boolean result. Write assertions inside the checking function. The grader calls it with a correct implementation and then with faulty versions.

## From Playground to Cargo

Outside the app, create a library with `cargo new --lib mailbox`. Put the first function in `src/lib.rs` as `pub fn accepts`. Keep the unit tests beside it. A file in `tests/` compiles as a separate crate and sees the public API, just like a library client. Create `tests/capacity.rs` with these contents.

```rust,ignore
use mailbox::accepts;

#[test]
fn no_space() {
    assert!(!accepts(0, 0));
}
```

```console
$ cd mailbox
$ cargo test
$ cargo test full
$ cargo test --test capacity
```

The first test command runs the suite. The second filters by name. The last selects the integration test file. Whatever comes after `--` goes to the test program. `cargo test -- --test-threads=1` runs one test at a time, and `cargo test -- --nocapture` shows what passing tests print, which is normally hidden.

`cargo test` also runs a third thing: the examples in the documentation. A code block inside a `///` comment is compiled and run as a test, so the example a reader copies can't go stale without anyone noticing:

```rust,ignore
/// Tells whether one more message fits.
///
/// ```
/// use mailbox::accepts;
/// assert!(accepts(9, 10));
/// ```
pub fn accepts(used: usize, capacity: usize) -> bool {
    used < capacity
}
```

Try changing the rule, observing a failure and then fixing it. Keep the case that exposed the bug as a regression test.
