## Using a value without taking ownership

The previous chapter ended with an annoyance: for a function to merely read a `String`, it had to take ownership and hand it back afterwards. Rust solves this with **references**. A reference is a way to point to a value without owning it. You write it with `&`:

```rust
fn length(text: &String) -> usize {
    text.len()
}

fn main() {
    let name = String::from("Ferris");
    let n = length(&name);
    println!("{name} has {n} bytes");   // name is still valid
}
```

`&name` creates a reference to `name`, and the parameter type, `&String`, says that the function takes a reference to a `String`, not a `String`. Since `length` doesn't own the text, nothing is dropped when it returns. Creating a reference is called **borrowing**: `length` borrows the text from `main`, uses it, and gives it back without you writing anything.

```memoria
--- inside `length`
main
  name: -> a  len 6, cap 6
length
  text: -> main.name
heap
  a: [F e r r i s]
```

The reference is a pointer to the variable `name` on the stack, which in turn points to the heap. When `length` returns, its frame goes away with the reference inside it, and the text stays whole with its owner.

## References that change things

A plain reference only lets you read. Trying to change the value through it is an error:

```rust,compile_fail,E0596
fn exclaim(text: &String) {
    text.push('!');
}

fn main() {
    let shout = String::from("look");
    exclaim(&shout);
}
```

E0596, *cannot borrow `*text` as mutable, as it is behind a `&` reference*. To change it, ask for a mutable reference, `&mut`, in three places: the variable must be `mut`, the call passes `&mut`, and the parameter is `&mut String`:

```rust,playground
fn exclaim(text: &mut String) {
    text.push('!');
}

fn main() {
    let mut shout = String::from("look");
    exclaim(&mut shout);
    exclaim(&mut shout);
    println!("{shout}");
}
```

The `&mut` in the call looks redundant, since the parameter already states the type. It is there for whoever reads `main`: just by looking at the line `exclaim(&mut shout)`, you can tell that `shout` may come out of it changed.

## The borrowing rule

At any given moment, a value can have:

- **any number of shared references** (`&`), or
- **exactly one mutable reference** (`&mut`),

but never both at the same time. Many readers or one writer.

It looks like an arbitrary restriction until you see what it prevents. This is the classic example:

```rust,compile_fail,E0502
let mut grades = vec![7, 9, 4];
let first = &grades[0];
grades.push(10);
println!("first: {first}");
```

`vec!` creates a `Vec`, a list that grows and that keeps its items on the heap the way a `String` keeps its characters. It gets a proper introduction in the collections chapter; here all that matters is that `push` adds an item at the end. The error is E0502, *cannot borrow `grades` as mutable because it is also borrowed as immutable*.

Why would this be dangerous? When the `Vec` runs out of reserved space, `push` asks for a bigger chunk of memory, copies the items there and gives the old chunk back. If the program compiled, `first` would still point to the old chunk, which has already been freed:

```memoria
--- what would happen if it compiled: after the `push`
main
  grades: -> b  len 4, cap 6
  first: -> a
heap
  a: freed
  b: [7 9 4 10]
```

The dashed red arrow is a pointer to freed memory, a *dangling pointer*. In C, reading through it sometimes works, sometimes returns garbage and sometimes crashes the program, and the result changes from one run to the next. In Rust, the program doesn't compile. The "many readers or one writer" rule is what guarantees that nobody changes a value while another part of the code is looking at it.

Two mutable references at the same time are rejected too, for the same reason:

```rust,compile_fail,E0499
let mut score = String::from("0-0");
let a = &mut score;
let b = &mut score;
a.push_str(" (half-time)");
b.push_str(" (full time)");
```

That's E0499, *cannot borrow `score` as mutable more than once at a time*.

## How long a borrow lasts

A borrow doesn't last until the end of the block. It lasts from the moment the reference is created until its **last use**. That's why this compiles:

```rust
let mut grades = vec![7, 9, 4];
let first = &grades[0];
println!("first: {first}");   // last use of first
grades.push(10);              // the borrow is already over
println!("{grades:?}");
```

It's the same code as the E0502 example with two lines swapped. The compiler sees that `first` isn't used after the `println!` and considers the borrow over at that point. This behavior has a name, *non-lexical lifetimes*, and often the fix for a borrowing error is just that: finish using the reference before you change the value.

The `{grades:?}`, with a colon and a question mark, prints the whole `Vec` in debug format, `[7, 9, 4, 10]`. It works with almost every type in the standard library.

## A reference can't outlive its owner

The other half of the safety story is that a reference can never outlive the value it points to. A function that tries to return a reference to one of its own variables doesn't compile:

```rust,compile_fail,E0106
fn greeting() -> &String {
    let text = String::from("hi");
    &text
}

fn main() {
    println!("{}", greeting());
}
```

When `greeting` returns, `text` goes out of scope and the `String` is dropped. The returned reference would point to nothing. The error is E0106, *missing lifetime specifier*, and the message talks about *lifetimes*, the subject of a later chapter. For now, the fix is the one from the previous chapter: return the whole `String`, with ownership, instead of a reference to it.

## When to use each one

When you write the type of a parameter, ask what the function does with the value:

- Only reads it? `&T`. This is the most common case.
- Changes it, but the caller stays the owner? `&mut T`.
- Stores it, returns it or consumes it? `T`, with ownership.

A `&T` is `Copy`: passing the same reference to two functions copies the pointer, and it stays valid. A `&mut T` is not, because two copies of it would be two writers.

And when the compiler rejects a borrow, before you reach for `.clone()`, see whether you can reorder the code so that the reference is done being used before the change. Most of the time, you can.
