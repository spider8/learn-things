## A piece of something else

Imagine a function that finds the first word of a text. With what you have seen so far, it could return the position where the word ends:

```rust
fn first_word_end(text: &String) -> usize {
    for (i, byte) in text.bytes().enumerate() {
        if byte == b' ' {
            return i;
        }
    }
    text.len()
}

fn main() {
    let mut sentence = String::from("café menu");
    let end = first_word_end(&sentence);
    sentence.clear();       // empties the text
    println!("{end}");      // 5, which no longer means anything
}
```

The number compiles and runs, but it has no connection to the text. After the `clear`, it is still 5 and points to a word that does not exist. The caller has to remember not to touch the sentence while using the number, and the compiler does not help.

A **slice** solves this. It is a reference to a contiguous piece of something else: some bytes of a `String`, some items of an array. Because it is a reference, the rules from the previous chapter apply to it, and the compiler starts watching that piece.

## String slices

A piece of a `String` is written with a range in square brackets, after a `&`:

```rust,playground
let sentence = String::from("café menu");
let menu = &sentence[6..10];
let start = &sentence[..5];   // from the start up to, not including, byte 5
let rest = &sentence[6..];    // from byte 6 to the end
let whole = &sentence[..];
println!("{menu} | {start} | {rest} | {whole}");
```

Look at the numbers: `café` takes 5 bytes, because the `é` takes two, and that is why `menu` starts at byte 6. Slice ranges count **bytes**, not letters.

```memoria
main
  sentence: -> a  len 10, cap 10
  menu: -> a[6]  from byte 6, len 4
heap
  a: [c a f C3 A9 · m e n u]
```

Each square on the heap is one byte. The `é` takes two, which are `C3` and `A9` in hexadecimal, and the `·` is the space.

The slice stores only two things: where the piece starts and how many bytes it has. It owns nothing. The bytes stay in the `String`, and `sentence` is the one that frees the memory.

The type of a string slice is `&str`. With it, the first word becomes a function that returns the piece itself:

```rust,compile_fail,E0502
fn first_word(text: &String) -> &str {
    for (i, byte) in text.bytes().enumerate() {
        if byte == b' ' {
            return &text[..i];
        }
    }
    &text[..]
}

fn main() {
    let mut sentence = String::from("café menu");
    let word = first_word(&sentence);
    sentence.clear();
    println!("{word}");
}
```

Now the same mistake does not compile. `word` borrows `sentence`, and `clear` needs a mutable borrow while `word` is still going to be used: the E0502 from the previous chapter. The bug that used to show up only at run time, as a meaningless number, has become a compile error.

## A string literal is a &str

Text written directly in the code, like `"hello"`, is also a `&str`. Its bytes live inside the executable itself, and the variable holds a slice that points there. That is why it is immutable: there is no owning `String` to change.

```rust
let greeting: &str = "good morning";
println!("{greeting} has {} bytes", greeting.len());
```

This gives you a practical rule for parameters: a function that only reads text should take `&str`, not `&String`. Then it accepts both. A `&String` turns into a `&str` on its own when you pass it to something that asks for `&str`, because the compiler knows how to convert one into the other. The reverse does not happen.

```rust
fn shout(text: &str) -> String {
    text.to_uppercase()
}

fn main() {
    let name = String::from("ferris");
    println!("{}", shout(&name));       // &String becomes &str
    println!("{}", shout("crab"));      // already a &str
    println!("{}", shout(&name[..3]));  // any slice at all
}
```

```figure three-strings
Where the bytes of each text live, and what reaches a function that asks for `&str`.
```

The `first_word` from earlier gets better with the same rule. With `text: &str` as the parameter, nothing in the body changes, and it now also accepts a string literal and the result of another cut.

Sometimes a function returns the text as it came in most cases and a modified copy in the others. For that, the standard library has `Cow<str>`, a type that is either a `&str` or a `String`, depending on what happened; one of the playground programs shows one.

## Cutting in the middle of a letter

Since ranges count bytes, you can ask for a cut that lands in the middle of a two-byte letter:

```figure slice-cutter
Drag the start and the end. A slice is an address and a length in bytes.
```

Rust does not let a `&str` with invalid UTF-8 exist, so the program panics:

```rust,should_panic
let word = String::from("café");
let piece = &word[0..4];   // the é takes bytes 3 and 4
println!("{piece}");
```

The message says exactly that: *end byte index 4 is not a char boundary*. With text that comes from outside, like what the user types, do not cut at fixed positions. Find the boundaries with methods that understand letters, such as `split_whitespace`, `find` or `chars`, which show up in the chapter *Vec, String and HashMap*.

For the same reason, there is no `text[0]` to get the first letter. A byte position does not tell you where a letter starts, and the compiler rejects the index:

```rust,compile_fail,E0277
let name = String::from("Émile");
let first = name[0];
println!("{first}");
```

E0277 says that *the type `str` cannot be indexed by `{integer}`*. For the first letter, use `name.chars().next()`, which will make sense in the chapter *Enums and match*.

"Letter" is a manner of speaking here. There are three levels: the byte, which is what ranges count; the `char`, which is what `chars` goes through; and the drawing a person sees on the screen, called a *grapheme*, which can join several `char`s:

```rust
let family = "👨‍👩‍👧";
let accent = "e\u{301}";     // an e followed by a loose accent
println!("{} bytes, {} chars: {family}", family.len(), family.chars().count());
println!("{} bytes, {} chars: {accent}", accent.len(), accent.chars().count());
```

The family is a single drawing, made of 5 `char`s and 18 bytes. The standard library stops at the `char`; whoever needs to count or cut what the reader sees, such as a text editor, uses the `unicode-segmentation` crate.

## Array slices

Arrays and `Vec` have slices too, of type `&[T]`: `&[i32]` is a run of integers, wherever it comes from.

```rust
fn sum(values: &[i32]) -> i32 {
    let mut total = 0;
    for v in values {
        total += v;
    }
    total
}

fn main() {
    let scores = [7, 9, 4, 10, 6];
    println!("all: {}", sum(&scores));
    println!("middle: {}", sum(&scores[1..4]));
    let list = vec![1, 2, 3];
    println!("from a Vec: {}", sum(&list));
}
```

It is the same reasoning as with `&str`: a function that takes `&[i32]` accepts a whole array, a piece of one, or a `Vec`, without copying anything. The `for v in values` goes through the slice handing out a reference to each item, and `+=` knows how to add a `&i32` to an `i32`.

Here too, an index outside the slice is a panic, not a read of someone else's memory. `&scores[3..9]` on a 5-item array ends with *range end index 9 out of range*.

## Summary

- A slice is a reference to a contiguous piece: `&str` for text, `&[T]` for items.
- It stores the start and the length, and it borrows from whoever owns the data.
- Ranges count bytes, and a cut in the middle of a letter is a panic.
- A string literal is a `&str`. Parameters that only read text take `&str`; those that only read items take `&[T]`.
