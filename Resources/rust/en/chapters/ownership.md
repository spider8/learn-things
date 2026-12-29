## Who gives the memory back

Every program asks for memory while it runs and, at some point, has to give it back. Languages handle this in two well-known ways. In C, the programmer calls `free` by hand, and that is where the classic bugs come from: forgetting to give memory back (a leak), giving it back twice, or still using what was already given back. In Java, Python, Go or JavaScript, a garbage collector periodically looks for what nobody uses anymore and frees it on its own, at the cost of pauses and extra memory.

Rust takes a third path: every value has **one owner**, and its memory is given back at the exact moment the owner stops existing. The compiler checks the ownership rules before it produces the executable, so there is no collector running, and freeing twice or using what was already given back becomes a compile error. Leaks become rare, but not impossible: the chapter on `Box`, `Rc` and `Weak` shows one. This chapter is about those rules, which go by the name *ownership*. They are the part of Rust that feels strangest to people coming from other languages, and almost every compiler error in the next few chapters comes from them.

## Stack and heap

To understand ownership, it helps to know where values live. A program uses two regions of memory.

The **stack** holds the variables of each function that is running. When a function is called, it gets a frame on the stack with room for its variables; when it returns, the whole frame goes away at once. The stack is fast and orderly, but it only holds things whose size is known at compile time: an `i32` is 4 bytes, a `bool` is 1, an array `[u8; 3]` is 3.

The **heap** holds things that can grow, or whose size is only known at runtime, like text the user typed. The program asks for a chunk of the size it needs and gets back an address; that address, a pointer, lives on the stack. This costs more: reserving space on the stack means adding a number to a register, while on the heap it means finding a free block, marking it as taken and, later, following the pointer to reach the data.

`String` is the example we'll use throughout the chapter. The characters live on the heap, and on the stack there is a small, fixed-size structure: the pointer to the characters, the length (`len`) and how much space is already reserved (`cap`).

```rust
let year = 2024;
let name = String::from("Ferris");
println!("{name}, {year}");
```

```memoria
main
  year: 2024
  name: -> a  len 6, cap 6
heap
  a: [F e r r i s]
```

The diagram shows memory right after those two lines. `year` lives entirely on the stack. `name` has a part in each place: the blue dot is the pointer, and the arrow shows where it points.

## The three rules

1. Each value has an owner, which is a variable or another value.
2. Each value has only one owner at a time.
3. When the owner goes out of scope, the value is dropped and its memory is given back.

You have already seen the third one happen without noticing. At the end of a block, the variables created in it stop existing; if one of them owns a `String`, Rust runs the code that gives the characters back to the system right there. That code is called `drop`, and the compiler inserts it in the right place without you writing anything.

```rust
{
    let note = String::from("temporary");
    println!("{note}");
}   // note goes out of scope: the bytes on the heap are given back here
// note no longer exists
```

The owner is another value when one thing holds another. A list of texts, a `Vec<String>`, owns the `String`s in it, and the variable owns the list. Ownership forms a tree with a variable at the root, and dropping the root drops the whole tree. That is why you can't walk away with one item and leave the rest as it was:

```rust,compile_fail,E0507
let names = vec![String::from("Ana"), String::from("Bia")];
let first = names[0];
println!("{first}");
```

E0507, *cannot move out of index of `Vec<String>`*, says that the list would be left with a hole: it would still think it owns a text that now belongs to someone else. The ways out are to copy the item with `.clone()`, which you will see shortly, or just to look at it, with the `&` of the next chapter.

## Move: ownership changes hands

The second rule is the surprising one. Look at what happens when a `String` is assigned to another variable:

```rust,compile_fail,E0382
let s1 = String::from("rustacean");
let s2 = s1;
println!("{s1} and {s2}");
```

The error is E0382, *borrow of moved value: `s1`*. The line `let s2 = s1;` doesn't copy the characters; it copies only the stack part (pointer, `len` and `cap`) and **transfers ownership** to `s2`. From then on, `s1` is no longer valid. This is called a *move*:

```memoria
--- before `let s2 = s1;`
main
  s1: -> a  len 9, cap 9
heap
  a: [r u s t a c e a n]
--- after
main
  s1: moved
  s2: -> a  len 9, cap 9
heap
  a: [r u s t a c e a n]
```

Why not keep both valid? Because of the third rule. If `s1` and `s2` both still owned the same bytes, at the end of the scope both would give them back, and freeing the same memory twice is one of C's classic bugs. The damage shows up later, when the same block is handed to two new texts:

```figure double-free
One owner, one return. With two owners, the same block goes back to the free list twice.
```

Today's allocators usually notice the simplest case and stop the program right away; when they don't, you get what the figure shows. With a single owner, only one `drop` happens.

A move is cheap: three numbers are copied, however long the text is. And it happens everywhere a value goes from one name to another, including when you call a function.

## Clone: when you want a real copy

If you want two independent strings, ask for the copy with `.clone()`:

```rust
let original = String::from("rustacean");
let copy = original.clone();
println!("{original} and {copy}");
```

```memoria
main
  original: -> a  len 9, cap 9
  copy: -> b  len 9, cap 9
heap
  a: [r u s t a c e a n]
  b: [r u s t a c e a n]
```

Now there are two chunks on the heap, each with its own owner. A `clone` costs as much as the text does: a string of a million characters means a million characters copied. That is why it is always explicit in Rust. When you see `.clone()` in code, it is a copy someone decided to make, and it is worth asking whether it was needed. The next chapter shows how to use a value without copying it or taking it for yourself.

## Copy: when assignment makes a copy

With numbers, none of this happens:

```rust
let a = 10;
let b = a;
println!("{a} and {b}");
```

Assignment does the same thing in both cases: it copies the bytes that are on the stack. The difference is what those bytes are. The four bytes of an `i32` are the whole number, and copying them gives two independent numbers. Those of a `String` are a pointer, and copying them would give two owners of the same block, the case in the figure above. So Rust keeps both names valid only when the type declares that copying the bytes is enough, by implementing the `Copy` trait.

The integers, `f32` and `f64`, `bool`, `char`, and tuples and arrays made only of `Copy` types, like `(i32, bool)` or `[u8; 4]`, are all `Copy`. A `String` is not, and the E0382 message says so in a note: *move occurs because `s1` has type `String`, which does not implement the `Copy` trait*. A type of your own can be `Copy` too, and the compiler checks that the claim is true: it rejects a type with a field that isn't `Copy` (E0204) and a type that has code of its own to run when it is dropped (E0184).

## When a value is dropped

The third rule talks about the end of the scope, and that is not the only moment. Here, `Notice` is a type that prints a line when it is dropped; how to write one of those is left for the chapter on `Box` and `Rc`:

```rust
# struct Notice(&'static str);
# impl Drop for Notice {
#     fn drop(&mut self) {
#         println!("goodbye, {}", self.0);
#     }
# }
# fn main() {
let _a = Notice("a");
let mut b = Notice("b");
println!("created: {} and {}", _a.0, b.0);
b = Notice("new b");         // goodbye, b
let _ = Notice("no name");   // goodbye, no name
println!("end: {}", b.0);
# }
```

The output shows three things. Assigning to a variable drops the value that was in it right away. `let _ = …` keeps nothing, and the value is dropped on the same line; `let _a = …`, with a name, keeps it until the end. And at the `}` the order is the reverse of creation: first `b`, then `_a`, because a value created later may depend on one created earlier.

And what if the value is only moved in one branch of an `if`? At compile time there is no telling whether it will still be there at the end. So the compiler sets aside a bit on the stack, the *drop flag*, which says whether the value has already left, and checks it at the `}`.

## Functions take ownership too

Passing a value to a function is like assigning it to a variable: a `String` is moved into the parameter, and an `i32` is copied.

```rust,compile_fail,E0382
fn print(text: String) {
    println!("{text}");
}   // text goes out of scope: the String is dropped here

fn main() {
    let greeting = String::from("good morning");
    print(greeting);
    print(greeting);
}
```

The first call takes ownership of `greeting` into `print`, and the text is dropped when that call returns. On the second call there is nothing left to pass: E0382. The figure puts everything the chapter has shown so far into one program:

```figure ownership-line-by-line
Go line by line: who owns each block on the heap, and which line gives it back.
```

The same error shows up in a common disguise, the loop. With `for _ in 0..2 { print(greeting); }` there is only one call in the code, and the second turn finds the variable empty. The E0382 message says *value moved here, in previous iteration of loop*, and the fix is to lend the text instead of handing it over.

It works the other way too: a function can return a value, and ownership goes with it back to the caller. A function that needs a `String` and wants to hand it back afterwards can take it and return it:

```rust
fn exclaim(mut text: String) -> String {
    text.push('!');
    text
}

fn main() {
    let shout = String::from("look");
    let shout = exclaim(shout);
    println!("{shout}");
}
```

It works, but it gets tiresome when the function only wants to **read** the text and return something else, like its length. We would have to return a tuple with the text and the result just to avoid losing the text. The next chapter solves this with references: letting a function borrow a value instead of handing it over.

## Summary

- Each value has an owner; when the owner goes out of scope, the value is dropped.
- Assigning or passing to a function **moves** the value: the old name is no longer valid.
- `.clone()` makes a full copy, and its cost grows with the size of the value.
- Assigning a value whose type implements `Copy` makes an implicit copy. The original name stays valid.
- The error that comes with all of this is E0382, use after move.
