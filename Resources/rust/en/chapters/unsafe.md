## What the compiler can't prove

Taking the two halves of a list and changing both is safe: they have no item in common. But write it with indices and the compiler rejects it.

```rust,compile_fail,E0499
fn main() {
    let mut data = [10, 20, 30, 40];
    let left = &mut data[..2];
    let right = &mut data[2..];
    left[0] += 1;
    right[1] += 5;
}
```

It looks at the signature of indexing, which asks to borrow all of `data`, and doesn't work out that `..2` and `2..` never meet. The checker only accepts what it can **prove**, and some correct programs are left out. Splitting a list, building a structure with pointers of your own and calling a function written in C are the most common cases.

For those there is `unsafe`, where the proof becomes yours. `Vec`, `Rc`, `RefCell` and `Mutex` are built that way inside, which is why you use them without ever writing the word.

## The five superpowers of `unsafe`

An `unsafe` block does **not** turn off the borrow checker. It only unlocks five extra operations:

- Dereferencing raw pointers (`*const T` and `*mut T`).
- Calling `unsafe fn` functions or methods (including C FFI).
- Accessing or modifying `static mut` variables (in the 2024 edition, creating a reference to one is denied by default; prefer a `Mutex` or an atomic type).
- Implementing an `unsafe trait` (such as `Send` or `Sync`).
- Reading fields of a `union`.

Dereferencing a raw pointer outside `unsafe` fails to compile with `E0133`:

```rust,compile_fail,E0133
fn main() {
    let x = 10;
    let p: *const i32 = &x;
    println!("{}", *p);
}
```

Notice what the error leaves out: **creating** the pointer is free. A raw pointer may be null, stale or aimed at the middle of nowhere, and only following it calls for care.

## Undefined behavior

In the five operations, you are the one who upholds the rules. Breaking them is **undefined behavior**: the compiler optimizes on the assumption that it never happens, and the program may work today, give another result tomorrow or corrupt memory somewhere else. There is no panic to warn you.

These are the rules most often broken:

- reading memory that was already freed, or past the end of the allocation;
- reading a value that was never written;
- following a null or misaligned pointer;
- creating a value the type doesn't allow, such as a `bool` that is neither 0 nor 1;
- changing the same data from two threads without a lock;
- having two live `&mut` to the same place.

The last one is a surprise, because nothing odd happens in memory. Open this program in the Playground and run it in Debug and then in Release:

```rust,playground
#[inline(never)]
fn store(a: &mut i32, b: &mut i32) -> i32 {
    *a = 1;
    *b = 2;
    *a
}

fn main() {
    let mut n = 0;
    let p = &raw mut n;
    // SAFETY: none! Both references point to the same `n`.
    let read = unsafe { store(&mut *p, &mut *p) };
    println!("{read} {n}");
}
```

Debug prints `2 2`. Release prints `1 2`: the function returned 1 from a place where memory holds 2. The optimizer did the right thing. Two `&mut` never point to the same place, so writing to `*b` can't have changed `*a`, and it returned the 1 it had just stored without reading it again. The one that lied was the `unsafe`.

A passing test proves nothing here. To hunt for this kind of defect there is **Miri**, which runs the program step by step and checks every access (`cargo +nightly miri run`). Two `&mut` to the same place are one of the defects it reports. It only sees what ran, so it pays to use it together with your tests.

## A safe abstraction

The idiomatic way to use `unsafe` is to isolate the minimal operation inside a **safe** function that checks all preconditions upfront and documents the proof in a `// SAFETY:` comment.

```rust
fn split_mut(slice: &mut [i32], mid: usize) -> (&mut [i32], &mut [i32]) {
    assert!(mid <= slice.len());
    let ptr = slice.as_mut_ptr();
    let len = slice.len();
    // SAFETY: `mid <= len`, so both halves stay within the original allocation
    // and cover disjoint ranges of memory.
    unsafe {
        (
            std::slice::from_raw_parts_mut(ptr, mid),
            std::slice::from_raw_parts_mut(ptr.add(mid), len - mid),
        )
    }
}

fn main() {
    let mut data = vec![10, 20, 30, 40];
    let (left, right) = split_mut(&mut data, 2);
    left[0] += 1;
    right[1] += 5;
    println!("{data:?}");
}
```

The block does the sum the checker can't do. Drag `mid`, go past the end of the list and then take out the `assert!`:

```figure split-at-mut
The `assert!` is what makes the `unsafe` inside safe for whoever is outside.
```

Callers of `split_mut` never write `unsafe`, and no value of `mid` can break the rules: either both halves are valid, or there is a panic first. A function like that is called *sound*. Without the `assert!` it would be *unsound*: a program with no `unsafe` written anywhere could call it with 5 and corrupt memory. The defect would be in the function, not in the caller, and that is the question for reviewing any `unsafe` block: *is there a safe use that breaks the rules?*

Sometimes the function has no way to check, or checking is expensive. Then it declares itself an `unsafe fn` and says in its documentation, under the heading `# Safety`, what the caller has to guarantee. The word changes sides: in an `unsafe` **block**, whoever wrote the block guarantees it; in an **`unsafe fn`**, whoever calls it does. `from_raw_parts_mut` is one of those.

The standard library already provides `split_mut` under the name `split_at_mut`. In real code, use that one.

## Talking to C

A function written in C has no borrows and no lifetimes, and the compiler can't see its body. You declare it in an `extern` block, and the whole declaration is `unsafe` because only you can guarantee that the types are right:

```rust
use std::ffi::{CStr, c_char};

unsafe extern "C" {
    safe fn fabs(x: f64) -> f64;
    fn strlen(text: *const c_char) -> usize;
}

fn length(text: &CStr) -> usize {
    // SAFETY: a `CStr` ends in a zero and stays alive during the call.
    unsafe { strlen(text.as_ptr()) }
}

fn main() {
    println!("{} {}", fabs(-3.5), length(c"café"));
}
```

Marked `safe`, `fabs` can be called from anywhere: it drops the sign of an `f64`, and it has an answer for all of them, even `NaN` and infinity. `strlen`, on the other hand, walks through memory until it finds a zero byte, and any old pointer would make it read what it shouldn't. That is why it stays `unsafe`, and `length` is the safe abstraction around it.

The `safe` is a promise of yours, and the compiler does not check it. `abs`, the integer sibling of `fabs`, looks like it deserves it too, and it doesn't: the positive of `i32::MIN` would be 2147483648, one more than an `i32` holds, and the C standard leaves that case undefined. On this Mac the call returns −2147483648 itself, and `man abs` records it under BUGS; another compiler may do something else. Rust's own `abs` has no such hole: on `i32::MIN` it panics in debug mode, and `checked_abs` returns `None`.

The border changes the types too. A `&str` carries its length and doesn't end in a zero, and C expects the opposite: for text you use `CStr`, which the literal `c"café"` creates, and for a slice you pass two things, the pointer and the number of items. The result above is `3.5 5`, because `strlen` counts bytes and the `é` takes two.
