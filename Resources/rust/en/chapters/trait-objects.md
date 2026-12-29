## Static dispatch and dynamic dispatch

When you write `fn show<T: Summary>(item: &T)` (or `item: &impl Summary`), the compiler generates a specialized copy of the function for each concrete type. That is **static dispatch**: fast, with no extra pointer, but a `Vec<T>` can hold only one concrete type `T` at a time.

To store different types in the same collection, such as buttons, charts and labels on one screen, we use a **trait object**: `&dyn Summary` or `Box<dyn Summary>`. The concrete method is looked up at run time through a function table (*vtable*).

```rust,playground
trait Shape {
    fn name(&self) -> &str;
    fn area(&self) -> f64;
}

struct Square(f64);
struct Circle(f64);

impl Shape for Square {
    fn name(&self) -> &str { "square" }
    fn area(&self) -> f64 { self.0 * self.0 }
}

impl Shape for Circle {
    fn name(&self) -> &str { "circle" }
    fn area(&self) -> f64 { std::f64::consts::PI * self.0 * self.0 }
}

fn main() {
    let shapes: Vec<Box<dyn Shape>> = vec![
        Box::new(Square(3.0)),
        Box::new(Circle(2.0)),
    ];
    for s in &shapes {
        println!("{}: {:.2}", s.name(), s.area());
    }
}
```

## The fat pointer (`data` + `vtable`)

A thin pointer like `Box<i32>` takes 1 machine word (8 bytes on 64-bit). `Box<dyn Shape>` takes **2 words** (16 bytes): a pointer to the data on the heap and a pointer to that concrete type's *vtable*.

In the example above, the two `Box`es are items of the `Vec` and live in its buffer, on the heap. Stored in variables, they are on the stack, and you can see the two words of each one:

```rust
# trait Shape {
#     fn name(&self) -> &str;
#     fn area(&self) -> f64;
# }
# struct Square(f64);
# struct Circle(f64);
# impl Shape for Square {
#     fn name(&self) -> &str { "square" }
#     fn area(&self) -> f64 { self.0 * self.0 }
# }
# impl Shape for Circle {
#     fn name(&self) -> &str { "circle" }
#     fn area(&self) -> f64 { std::f64::consts::PI * self.0 * self.0 }
# }
let a: Box<dyn Shape> = Box::new(Square(3.0));
let b: Box<dyn Shape> = Box::new(Circle(2.0));
println!("{} {:.2}, {} {:.2}", a.name(), a.area(), b.name(), b.area());
println!("{} bytes", size_of_val(&a)); // the fat pointer, not the square
```

At compile time, the program doesn't know which type is behind `b`. How does the call `b.area()` find the circle's function? Follow it, and compare it with `a.area()` and with the generic version:

```figure vtable-dispatch
A `dyn` carries its type's table with it, and the call goes through that table.
```

The table exists once for each pair of type and trait, in the executable, however many values the program creates. It isn't inside the value: a `Square` still takes the 8 bytes of its `f64`, and only someone looking at it through a `dyn` carries the second pointer. C++ does the opposite, and the pointer to the table lives in every object.

The first three rows are there for dropping. When `b` goes out of scope, the `Box` has to free a value whose type it doesn't know: the table says which function to call first and how many bytes to give back. `Square` and `Circle` have nothing to drop, so their `drop` entry is empty. The order of the rows is the compiler's choice, and no program should rely on it.

The price of a call through `dyn` is reading the table and jumping to an address known only at run time. That is a few nanoseconds, and it hardly ever shows. What weighs more is what you lose: in the generic version the compiler sees the body of `area` and can paste it in place of the call, and from there simplify the whole calculation. In a loop adding up the area of millions of shapes, that makes a difference.

## Dyn compatibility (`E0038`)

Not every trait can become `dyn Trait`. The table needs one fixed row for each method, and the caller only knows the trait. Every rejection comes from one of those two things:

- **Returning `Self` by value**: the caller would have to set aside room for a value whose size it doesn't know.
- **A generic method** (`fn read<T>(&self, x: T)`): each `T` is a different function, and the table would need a row for every possible type.
- **An `async fn`**: each type returns a different future, with a different size. It is the same problem as `Self`.
- **A function with no `self`** (`fn new() -> i32`): with no object, there is nowhere to read the table from.

In all these cases the compiler rejects it with `E0038`:

```rust,compile_fail,E0038
trait Clonable {
    fn duplicate(&self) -> Self;
}

fn use_it(x: &dyn Clonable) {
    let _ = x.duplicate();
}

fn main() {}
```

To make a trait dyn-compatible, avoid returning `Self` by value in dynamically dispatched methods (return `Box<dyn Trait>` instead), or gate the offending method with `where Self: Sized`. That takes the method out of the table: the trait works with `dyn` again, and the method can only be called on concrete types.

There is also a hidden `'static`: `Box<dyn Shape>` means `Box<dyn Shape + 'static>`, a value that holds no borrowed reference. If your type keeps a `&'a str`, write `Box<dyn Shape + 'a>`, with the lifetime of what it borrows.

## Choosing between `enum`, generics and `dyn Trait`

All three solve "several types, one behavior", and they differ in who can add a type and in what you pay for it:

| | `enum` | generic | `dyn Trait` |
|---|---|---|---|
| Who can create a new type | only your crate | anyone | anyone |
| Mixed types in one list | yes | no | yes |
| Size of each item | that of the largest variant | that of the type itself | 16 bytes, plus the value on the heap |
| Cost of the call | a `match` | direct, may vanish | one read of the table |
| Generated code | just one | one copy per type | just one |
| A forgotten case | the `match` doesn't compile | doesn't apply | doesn't apply |

- Use **generics (`impl Trait`)** when the concrete types are known at compile time and performance matters.
- Use an **`enum`** when every variant is known in your crate, as with `Token`: no heap allocation and exhaustive `match`.
- Use **`Box<dyn Trait>` or `&dyn Trait`** when callers need to plug in their own types, or to unify heterogeneous errors as `Result<T, Box<dyn std::error::Error>>`.
