## Files and persistence

Earlier programs lost their data when they exited. The `std::fs` module reads and writes files on disk, while `std::path::Path` and `PathBuf` handle paths cleanly without hardcoding `/` or `\`.

For small files, `fs::write` and `fs::read_to_string` do the job in one call. When files can be large, `BufReader` and `BufWriter` avoid a system call on every byte.

```rust,playground
use std::fs;

fn main() -> std::io::Result<()> {
    let path = std::env::temp_dir().join(format!("learnrust-demo-{}.txt", std::process::id()));
    fs::write(&path, "theme=dark\nlang=en\n")?;
    let contents = fs::read_to_string(&path)?;
    for line in contents.lines() {
        println!("{line}");
    }
    fs::remove_file(&path)?;
    Ok(())
}
```

With `BufReader`, the loop reads one line at a time and reuses the same `String`:

```rust,playground
use std::fs::{self, File};
use std::io::{BufRead, BufReader};

fn main() -> std::io::Result<()> {
    let path = std::env::temp_dir().join(format!("learnrust-bufreader-{}.txt", std::process::id()));
    fs::write(&path, "theme=dark\nlang=en\n")?;

    let mut reader = BufReader::new(File::open(&path)?);
    let mut line = String::new();
    while reader.read_line(&mut line)? > 0 {
        print!("{line}");
        line.clear();
    }

    fs::remove_file(&path)?;
    Ok(())
}
```

```memoria
--- BufReader::new(...)
main
  reader: -> buf  pos 0, cap 8192
heap
  buf: empty
--- first read_line
main
  reader: -> buf  pos 11, cap 8192
  line: -> s  len 11
heap
  buf: [t h e m e = d a r k \n]
  s: [t h e m e = d a r k \n]
```

Creating the `BufReader` reads nothing. The first read fills the buffer with as much as fits, and the next ones come from memory until it runs out; the diagram shows only the first line of the file. The 8 KiB is the standard library's current size, not a promise.

> Watch out for `Path::join`: if the argument is an absolute path (such as `"/etc/hosts"`), `join` replaces the base path instead of appending to it.

To avoid corrupting a saved file if the program crashes mid-write, write to a temporary file in the same directory first and swap it into place with `fs::rename`.

## Serde and JSON

In practice, Rust programs almost always exchange JSON with `serde` and `serde_json`. `serde` generates serialization and deserialization code at compile time via `#[derive(Serialize, Deserialize)]`, with no runtime reflection.

In a Cargo project (you can try it via **Export Cargo…** in the Playground), add the dependencies to `Cargo.toml`:

```toml
[dependencies]
serde = { version = "1", features = ["derive"] }
serde_json = "1"
```

```rust,ignore
use serde::{Deserialize, Serialize};

#[derive(Debug, Serialize, Deserialize)]
struct User {
    name: String,
    points: u32,
}

fn main() -> Result<(), serde_json::Error> {
    let u = User { name: "Ana".into(), points: 42 };
    let json = serde_json::to_string(&u)?;
    let back: User = serde_json::from_str(&json)?;
    println!("{json} -> {back:?}");
    Ok(())
}
```

Even without external crates, understanding how JSON escapes special characters (`"`, `\`, `\n`) helps debug integrations and build lightweight formats with the standard library alone:

```rust
fn escape_json(s: &str) -> String {
    let mut out = String::with_capacity(s.len() + 2);
    out.push('"');
    for c in s.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            _ => out.push(c),
        }
    }
    out.push('"');
    out
}

fn main() {
    println!("{}", escape_json("Hello, \"Rust\"\nLine 2"));
}
```

This example is a teaching subset, not a complete escape: it handles only the three most common cases. For the output to always be valid JSON, [RFC 8259](https://www.rfc-editor.org/rfc/rfc8259.html#section-7) also requires escaping every control character from U+0000 to U+001F, such as carriage return (`\r`) and tab (`\t`). The *Serialize to JSON* exercise completes the list.

## Clippy and Rustfmt

Writing idiomatic Rust gets much faster when you let two official tools review your code:

- **Rustfmt (`cargo fmt`)** formats indentation, spacing and line breaks to the community standard. In CI, `cargo fmt --check` checks formatting without editing files.
- **Clippy (`cargo clippy`)** checks hundreds of common patterns and suggests cleaner, safer or faster rewrites — such as preferring `.is_empty()` over `.len() == 0`, dropping needless `.clone()` on `Copy` types and simplifying single-arm `match` expressions.

```console
$ cargo fmt
$ cargo fmt --check
$ cargo clippy --all-targets -- -D warnings
```

In the **Playground**, the **Format** and **Clippy** buttons in the tab bar run your locally installed `rustfmt` and `cargo clippy` directly. Try typing `if v.len() == 0` in the Playground and clicking **Clippy** to see the lint appear with a clickable line link.
