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

`vec!` creates a `Vec`, a list that grows and that keeps its items on the heap the way a `String` keeps its characters. It gets a proper introduction in the chapter *Vec, String and HashMap*; here all that matters is that `push` adds an item at the end. The error is E0502, *cannot borrow `grades` as mutable because it is also borrowed as immutable*.

Why would this be dangerous? When the `Vec` runs out of reserved space, `push` asks for a bigger chunk of memory, copies the items there and gives the old chunk back. If the program compiled, `first` would still point to the old chunk:

```figure push-moves-the-buffer
`push` may move the items, and `first` would still point at the old place.
```

A pointer to freed memory is called a *dangling pointer*. In C, reading through it sometimes works, sometimes returns garbage and sometimes crashes the program, and the result changes from one run to the next. In Rust, the program doesn't compile, even when there is room to spare and nothing would move: the rule guards against the worst case, because the capacity is only known at runtime.

Two mutable references at the same time are rejected too:

```rust,compile_fail,E0499
let mut score = String::from("0-0");
let a = &mut score;
let b = &mut score;
a.push_str(" (half-time)");
b.push_str(" (full time)");
```

That's E0499, *cannot borrow `score` as mutable more than once at a time*. In this program `a` and `b` point at the variable `score`, which stays put even if the text moves to another chunk, and both writes would have worked. The rule is there for the other cases. One writer can hold a pointer into the text while the other makes it grow and move to another chunk. If each one were in its own thread, both would write to the same byte at the same time, a data race. And the compiler optimizes on the strength of the rule: since nobody else touches what is behind a `&mut`, it can keep the value in a register instead of reading memory again.

What the rule forbids is two writers in the **same** place. Two different fields of a struct can each have a `&mut`, because the compiler sees that they are separate. It can't see that with the items of a `Vec`: `&mut grades[0]` and `&mut grades[1]` give E0499, since an index can be any number. That is what `split_at_mut` is for. It cuts the list into two parts that don't overlap:

```rust
let mut grades = [7, 9, 4, 10];
let (start, end) = grades.split_at_mut(2);
start[0] = end[1];
end[0] += 1;
println!("{grades:?}");   // [10, 9, 5, 10]
```

## How long a borrow lasts

A borrow doesn't last until the end of the block. It lasts from the moment the reference is created until its **last use**:

```figure borrow-lifelines
The bar is the life of the reference: from the `&` to its last use.
```

The second program in the figure, in full, compiles:

```rust
let mut grades = vec![7, 9, 4];
let first = &grades[0];
println!("first: {first}");   // last use of first
grades.push(10);              // the borrow is already over
println!("{grades:?}");
```

It's the same code as the E0502 example with two lines swapped. This behavior has a name, *non-lexical lifetimes*, and often the fix for a borrowing error is just that: finish using the reference before you change the value.

The `{grades:?}`, with a colon and a question mark, prints the whole `Vec` in debug format, `[7, 9, 4, 10]`. It works with almost every type in the standard library.

Two cases stretch the bar without the last use showing in the code. The first is the loop in the figure: `for` uses the reference on every turn. The second is values that do something when they are dropped: the drop counts as a use, and the borrow goes on until the `}`. That is how it works with the lock of a `Mutex`, which you will meet in the chapter *Threads and communication*.

## A reference can't outlive its owner

The other half of the safety story is that a reference can never outlive the value it points to. Here `r` is born outside the block and ends up pointing to a text that only exists inside it:

```rust,compile_fail,E0597
let r;
{
    let text = String::from("hi");
    r = &text;
}
println!("{r}");
```

The error is E0597, *`text` does not live long enough*. At the `}`, `text` goes out of scope and the `String` is dropped; the `println!` would read freed memory. The message shows the three lines that matter: where the borrow started, where the owner was dropped and where the reference is still used.

A function that returns a reference to one of its own variables has the same flaw, because the variable ends along with the function. The number is a different one, E0515, *cannot return reference to local variable*. The fix is the one from the previous chapter: return the whole `String`, with ownership, instead of a reference to it. The chapter *Lifetimes* comes back to this case.

## When to use each one

When you write the type of a parameter, ask what the function does with the value:

- Only reads it? `&T`. This is the most common case.
- Changes it, but the caller stays the owner? `&mut T`.
- Stores it, returns it or consumes it? `T`, with ownership.

A `&T` is `Copy`: passing the same reference to two functions copies the pointer, and it stays valid. A `&mut T` is not, because two copies of it would be two writers. Even so, you can pass a `&mut` to two functions, one after the other:

```rust
fn exclaim(text: &mut String) {
    text.push('!');
}

fn insist(text: &mut String) {
    exclaim(text);
    exclaim(text);   // text is still valid
}

fn main() {
    let mut shout = String::from("look");
    insist(&mut shout);
    println!("{shout}");
}
```

When you pass `text`, Rust doesn't hand it over: it makes a new, shorter borrow out of it, as if you had written `&mut *text`, and `text` sits still until that borrow ends. This is called a *reborrow*. A plain assignment doesn't do it: `let other = text;` moves the reference, and using `text` afterwards is E0382.

And when the compiler rejects a borrow, before you reach for `.clone()`, see whether you can reorder the code so that the reference is done being used before the change. Most of the time, you can. There is a famous case where you can't, and the code is right: look up a key in a map with `get_mut`, return what you found and, if there was nothing, insert. The compiler still rejects it, with E0499, and the `entry` method, from the chapter *Vec, String and HashMap*, does it in one line.
