## Deciding with if

`if` tests a condition and picks a path. Nothing new so far, except that there are no parentheses around the condition:

```rust
let temperature = 31;
if temperature > 30 {
    println!("hot");
} else if temperature < 15 {
    println!("cold");
} else {
    println!("pleasant");
}
```

Where Rust differs from many languages is in what the condition can be: only a `bool`. In C, JavaScript or Python, a nonzero number or a non-empty string counts as true. Rust has no such conversion:

```rust,compile_fail,E0308
let items = 3;
if items {
    println!("the cart has items");
}
```

The error is E0308, *expected `bool`, found integer*. The fix is to say what you actually want to know: `if items > 0`. It looks like red tape, but it removes a whole class of mistakes, like testing a counter when you meant to test something else.

## if returns a value

In the previous chapter you saw that a block ends in an expression and evaluates to whatever that expression evaluates to. `if` is an expression too: each arm is a block, and the whole `if` evaluates to the arm that ran. That is why it can sit on the right-hand side of a `let`:

```rust
let orders = 12;
let shipping = if orders >= 10 { 0 } else { 15 };
println!("shipping: ${shipping}");
```

Rust has no ternary operator (`condition ? a : b`) because it doesn't need one: `if` already does that job. For this to work, both arms must have the same type, since `shipping` can only have one:

```rust,compile_fail,E0308
let orders = 12;
let shipping = if orders >= 10 { 0 } else { "to be calculated" };
println!("{shipping}");
```

E0308 again, this time with the message *`if` and `else` have incompatible types*. The compiler points at both arms and tells you the type of each.

An `if` without an `else`, used as a value, doesn't work either: when the condition is false, there would be no value at all.

## loop

`loop` repeats a block forever, until a `break`. `continue` skips to the next iteration:

```rust
let mut n = 0;
loop {
    n += 1;
    if n % 2 == 0 {
        continue;   // skip the even numbers
    }
    if n > 7 {
        break;
    }
    println!("{n}");
}
```

`loop` is an expression too. The value you pass to `break` becomes the value of the whole `loop`, which is handy for retrying something until it works and keeping the result:

```rust
let mut attempt = 1;
let square = loop {
    if attempt * attempt > 50 {
        break attempt * attempt;
    }
    attempt += 1;
};
println!("first square above 50: {square}");
```

With nested loops, `break` and `continue` apply to the innermost one. To get out of the outer one, give it a name, a label that starts with a single quote:

```rust
'rows: for row in 1..=3 {
    for column in 1..=3 {
        if row * column == 4 {
            println!("found 4 at {row},{column}");
            break 'rows;
        }
    }
}
```

```figure labelled-break
`break` leaves the inner loop; with the label, it leaves both.
```

## while

`while` repeats as long as the condition is true. It is the right loop when you don't know how many iterations it will take, only when to stop:

```rust
let mut balance = 100;
let mut months = 0;
while balance > 0 {
    balance -= 30;
    months += 1;
}
println!("{months} months");
```

Watch the type: if `balance` were a `u32`, the fourth subtraction would try to reach −20, and a `u32` has no negative values. In debug mode that is a `panic!`, as in the previous chapter. With `i32`, the arithmetic goes through −20 without trouble and the loop ends.

The condition can also be "as long as there is an item to take from the list". That is written `while let`, and it is left for the chapter *Enums and match*, together with `if let`.

## for

To walk through a sequence, use `for`. It works with ranges and with arrays:

```rust
for i in 1..4 {
    print!("{i} ");      // 1 2 3: the end is left out
}
println!();
for i in 1..=4 {
    print!("{i} ");      // 1 2 3 4: with =, the end is included
}
println!();
for i in (1..=3).rev() {
    print!("{i} ");      // 3 2 1
}
println!();

let grades = [7, 9, 4];
for grade in grades {
    print!("{grade} ");
}
println!();
```

A range only moves forward. When its start is greater than its end, as in `for i in 5..=1`, it is empty and the body never runs, with no error. To count down, use `.rev()`, as in the third loop; to go four by four, `.step_by(4)`.

```figure range-stepper
Pick a range and see which numbers the body gets.
```

You can walk through an array with a `while` and an index, but `for` is better for two reasons. First, there is no index to get wrong: with `while i <= grades.len()` instead of `<`, the last iteration reads past the end of the array and the program panics. Second, `for` doesn't need to check the bounds on every access, because it only produces valid positions in the first place.

```rust,should_panic
let grades = [7, 9, 4];
let mut i = 0;
while i <= grades.len() {     // <= instead of <
    println!("{}", grades[i]);
    i += 1;
}
```

When you need the index as well, ask for both: `for (i, grade) in grades.iter().enumerate()`. That `.iter()`, and everything else you can do with it, is the subject of the chapter *Closures and iterators*.

## Which loop to use

- `for` to walk through a range or a collection. It is the most common.
- `while` when stopping depends on a condition that changes inside the loop.
- `loop` when the exit is in the middle of the block, or when the loop needs to return a value.

In all three, the stopping condition is your responsibility. A loop that never ends compiles without a warning; in the exercises, each test has 3 seconds to finish, and an endless loop shows up as an interrupted test.
