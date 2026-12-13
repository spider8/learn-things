## Static dispatch and dynamic dispatch

When you write `fn show<T: Summary>(item: &T)` (or `item: &impl Summary`), the compiler generates a specialized copy of the function for each concrete type. That is **static dispatch**: fast and zero overhead, yet a `Vec<T>` can hold only one concrete type `T` at a time.

To store different types in the same collection — such as buttons, charts and labels on one screen — we use a **trait object**: `&dyn Summary` or `Box<dyn Summary>`. The concrete method is looked up at run time through a function table (*vtable*).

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

```memoria
main
  s1: -> sq  + vtable(Square)
  s2: -> ci  + vtable(Circle)
heap
  sq: [3.0]
  ci: [2.0]
```

Because of this fat pointer, `&dyn Trait` and `Box<dyn Trait>` have a fixed size on the stack even when `Square` and `Circle` have completely different sizes.

## Dyn compatibility (`E0038`)

Not every trait can become `dyn Trait`. If a method returns `Self` by value or takes generic type parameters (`fn read<T>(&self, x: T)`), the compiler cannot build a fixed *vtable* entry and rejects it with `E0038`.

```rust,compile_fail,E0038
trait Clonable {
    fn duplicate(&self) -> Self;
}

fn use_it(x: &dyn Clonable) {
    let _ = x.duplicate();
}

fn main() {}
```

To make a trait dyn-compatible, avoid returning `Self` by value in dynamically dispatched methods (return `Box<dyn Trait>` instead), or gate the offending method with `where Self: Sized` so it is callable only on concrete types.

## Choosing between `enum`, generics and `dyn Trait`

- Use **generics (`impl Trait`)** when the concrete types are known at compile time and performance matters.
- Use an **`enum`** when the set of variants is closed and known in your crate — no heap allocation and exhaustive `match`.
- Use **`Box<dyn Trait>` or `&dyn Trait`** when callers need to plug in their own types, or to unify heterogeneous errors as `Result<T, Box<dyn std::error::Error>>`.
