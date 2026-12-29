## How long a reference is valid

The chapter *References and borrowing* left you with a rule: a reference can never point to a value that has already been dropped. The compiler guarantees this by comparing how long each thing lives. That span, from the moment a reference is created to its last use, is its *lifetime*.

In most code, the compiler works out lifetimes on its own and you never see them. When a value dies before a reference to it, the error is E0597:

```rust,compile_fail,E0597
fn main() {
    let r;
    {
        let x = 5;
        r = &x;
    }
    println!("{r}");
}
```

`x` lives only until the end of the inner block, and `r` is used after that. If the program ran, `r` would point to a spot on the stack that may already hold something else.

## Functions that return references

The case that needs your help is a function that takes references and returns one. This one returns the longer of two strings:

```rust,compile_fail,E0106
fn longest(a: &str, b: &str) -> &str {
    if a.len() >= b.len() { a } else { b }
}

fn main() {
    println!("{}", longest("pineapple", "fig"));
}
```

The compiler does not know whether the returned reference comes from `a` or from `b`; that depends on the text at run time. Without knowing, it cannot check, at the call site, whether the result is used after one of the two has died. The signature has to say.

A lifetime is written with an apostrophe and a short name, by convention `'a`, declared between `<` and `>` like a generic:

```rust
fn longest<'a>(a: &'a str, b: &'a str) -> &'a str {
    if a.len() >= b.len() { a } else { b }
}

fn main() {
    let fruit = String::from("pineapple");
    let result;
    {
        let other = String::from("fig");
        result = longest(fruit.as_str(), other.as_str());
        println!("{result}");
    }
}
```

The signature says: there is some span `'a` during which both `a` and `b` are valid, and the returned reference is valid for that same span. In practice, the result is valid as long as **both** are, that is, for the shorter of the two. Using the result after one of the strings has died does not compile, even if, in this case, the result would be the other one:

```rust,compile_fail,E0597
fn longest<'a>(a: &'a str, b: &'a str) -> &'a str {
    if a.len() >= b.len() { a } else { b }
}

fn main() {
    let fruit = String::from("pineapple");
    let result;
    {
        let other = String::from("fig");
        result = longest(fruit.as_str(), other.as_str());
    }
    println!("{result}");
}
```

Annotating a lifetime does not change how long anything lives. It describes how the references relate to each other, and the compiler uses that description to check both ends: the function body has to keep the promise the signature makes, and the caller has to respect it.

## Tie only what you need

If the returned reference can only come from one of the parameters, only that one gets the `'a`. The other stays free and can die earlier:

```rust,playground
fn before<'a>(text: &'a str, separator: &str) -> &'a str {
    match text.find(separator) {
        Some(i) => &text[..i],
        None => text,
    }
}

fn main() {
    let line = String::from("name=Ana");
    let key;
    {
        let separator = String::from("=");
        key = before(&line, &separator);
    }
    println!("{key}");
}
```

Tying everything to the same `'a` "just to be safe" would make the function stricter than it needs to be: with `separator: &'a str`, this `main` would not compile.

Compare the two functions side by side. Switch the signature and move the `println!`, and watch how far `'a` goes:

```figure lifetime-overlap
`'a` is the stretch where the references tied to it are valid. The result has to fit inside it.
```

## When you do not have to write it

The first programs in this course returned references without any `'a`, like `first_word(text: &str) -> &str`. The compiler applies three rules, called *lifetime elision*, that cover the common cases:

1. Each parameter that is a reference gets its own lifetime.
2. If there is exactly one lifetime among the parameters, as when only one of them is a reference, the output gets that lifetime.
3. In a method with `&self` or `&mut self`, the output gets the lifetime of `self`.

If the output still has no lifetime after the rules, you get E0106, and you write it yourself. That is what happened with `longest`: two input references, and no rule decides.

```figure elision-rules
The three rules, one at a time.
```

Notice that none of the three looks at the body of the function. They are a guess about the signature, and the body is checked afterwards against what they wrote.

## Structs that hold references

A struct can hold a reference instead of a value it owns, as long as it says for how long:

```rust
struct Excerpt<'a> {
    part: &'a str,
}

impl<'a> Excerpt<'a> {
    fn first_sentence(text: &'a str) -> Excerpt<'a> {
        let end = text.find('.').map_or(text.len(), |i| i + 1);
        Excerpt { part: &text[..end] }
    }
}

fn main() {
    let book = String::from("It was dark. End.");
    let e = Excerpt::first_sentence(&book);
    println!("{}", e.part);
}
```

`Excerpt<'a>` means an excerpt cannot outlive the text it came from. The excerpt copies nothing: it points into the book's `String`.

```memoria
main
  book: -> a  len 17, cap 17
  e: -> a[0]  part, len 12
heap
  a: [I t · w a s · d a r k . · E n d .]
```

If the book is dropped before the excerpt is used, it is E0597 again. The struct carries the same rule as any reference.

In a method of that struct, rule 3 can write less than you wanted. This one returns a piece of the text:

```rust,compile_fail,E0597
struct Excerpt<'a> {
    part: &'a str,
}

impl<'a> Excerpt<'a> {
    fn start(&self) -> &str {
        &self.part[..2]
    }
}

fn main() {
    let book = String::from("It was dark. End.");
    let start;
    {
        let e = Excerpt { part: &book };
        start = e.start();
    }
    println!("{start}");
}
```

The book is still alive, and yet it doesn't compile. With no lifetime written, the output got the one from `&self`: the result ended up tied to the excerpt `e`, which dies at the `}`, when it really points into the book. Say where it comes from, with `fn start(&self) -> &'a str`, and the program compiles. The `'a` is that of the text, and the excerpt is free to go.

## 'static

One lifetime has a reserved name: `'static`, for something that is valid until the program ends. Every string literal is a `&'static str`, because its bytes live inside the executable itself:

```rust
fn greeting(hour: u32) -> &'static str {
    if hour < 12 { "good morning" } else { "good afternoon" }
}

fn main() {
    println!("{}", greeting(9));
}
```

The word also shows up as a bound, in `T: 'static`, and there it means something else. It doesn't ask for the value to last the whole program: it asks that the value **hold no borrowed reference**, so that whoever receives it can keep it for as long as they like.

```rust,compile_fail,E0597
fn keep<T: 'static>(_value: T) {}

fn main() {
    let name = String::from("Ana");
    keep(5);
    keep(name.clone());
    keep(&name);
}
```

The number and the `String` pass, even though they were created just now and are dropped right after. The reference `&name` doesn't, because it depends on a variable in `main`. This is the bound `thread::spawn` puts on what a thread takes with it, and you will meet it in the chapter *Threads and communication*.

When the compiler suggests `'static` to fix an error, be suspicious. Almost always the problem is a reference to something that dies too soon, and the way out is to return an owned value (a `String` instead of a `&str`) or to make the value live longer, not to promise that it lasts forever.

## Summary

- A reference's lifetime is the span in which it is used; it cannot last longer than the value.
- A function that returns a reference and takes more than one has to say which one it comes from: `fn f<'a>(x: &'a str, y: &'a str) -> &'a str`.
- Annotations describe relationships; they do not change how long anything lives. Tie only the parameters the output can come from.
- With one input reference, or with `&self`, the elision rules write the lifetime for you.
- A struct that holds a reference takes a lifetime: `struct Excerpt<'a>`. A method that returns a piece of the text, not of the struct, says `-> &'a str`.
- `'static` is the lifetime of string literals, and `T: 'static` means "holds nothing borrowed". It is not a fix for a short borrow.
