## Declarative macros (`macro_rules!`)

While functions take values of fixed types, a **macro** transforms source code before type checking. That allows variable numbers of arguments (like `vec![]` and `println!`) or eliminating repetitive boilerplate.

```rust,playground
macro_rules! map {
    ( $( $key:expr => $val:expr ),* $(,)? ) => {{
        let mut m = std::collections::HashMap::new();
        $( m.insert($key, $val); )*
        m
    }};
}

fn main() {
    let scores = map! {
        "Ana" => 9,
        "Bea" => 10,
    };
    println!("Ana={}, total={}", scores["Ana"], scores.len());
}
```

Each capture uses a fragment specifier: `$x:expr` (expression), `$n:ident` (identifier), `$t:ty` (type) or `$tok:tt` (token tree). Declarative macros are **hygienic**: a local binding created inside a macro (such as `m` above) never collides with a caller variable of the same name. Hygiene covers local variables; a function or type declared by the macro is visible under the name it wrote.

For complex code generation on structs and enums (such as `#[derive(Serialize)]`), Rust also supports **procedural macros**, written in a separate crate with `proc-macro = true` in `Cargo.toml`.

> Reach for functions, generics and traits whenever they fit. Save macros for variable arity or syntax that functions cannot express.

## The five superpowers of `unsafe`

Rust's borrow checker rejects some valid programs when it cannot statically prove memory safety (for example, splitting a mutable slice into two disjoint halves or calling C libraries). For those cases, Rust provides `unsafe` blocks.

An `unsafe` block does **not** turn off the borrow checker. It only unlocks five extra operations:

- Dereferencing raw pointers (`*const T` and `*mut T`).
- Calling `unsafe fn` functions or methods (including C FFI).
- Accessing or modifying `static mut` variables (in the 2024 edition, creating a reference to one is denied by default; prefer a `Mutex` or an atomic type).
- Implementing an `unsafe trait` (such as `Send` or `Sync`).
- Reading fields of a `union`.

In these operations, you are the one who upholds the rules. Breaking them is **undefined behavior**: the compiler optimizes on the assumption that it never happens, and the program may work today, give another result tomorrow or corrupt memory somewhere else. There is no panic to warn you.

Dereferencing a raw pointer outside `unsafe` fails to compile with `E0133`:

```rust,compile_fail,E0133
fn main() {
    let x = 10;
    let p: *const i32 = &x;
    println!("{}", *p);
}
```

## Safe abstractions over `unsafe`

The idiomatic way to use `unsafe` is to isolate the minimal operation inside a **safe** function that checks all preconditions upfront and documents the proof in a `// SAFETY:` comment.

```memoria
main
  data: -> buf  len 4
  left: -> buf[0]  len 2 (&mut)
  right: -> buf[2]  len 2 (&mut)
heap
  buf: [10 20 30 40]
```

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

Callers of `split_mut` never write `unsafe`: the function's contract guarantees the two returned mutable slices never alias the same element. The standard library already provides this function, `split_at_mut`; in real code, use that one.
