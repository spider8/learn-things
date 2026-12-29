## Files and persistence

Earlier programs lost their data when they exited. The `std::fs` module reads and writes files on disk, while `std::path::Path` and `PathBuf` handle paths cleanly without hardcoding `/` or `\`.

`Path` is to a file name what `str` is to a text, and they are not the same thing. A name on disk may hold bytes that don't form valid UTF-8. That is why `path.to_str()` returns an `Option`, and to show a path on screen there is `path.display()`, which replaces whatever it can't read with `�`.

For small files, `fs::write` and `fs::read_to_string` do the job in one call:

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

A large file doesn't have to fit in memory all at once, and reading it bit by bit brings a new cost. Your program doesn't touch the disk: on every `read` or `write` it stops and hands control to the operating system, which does the work and comes back. That round trip is a **system call**, and it costs far more than copying a byte.

`BufReader` trades many trips for a few. It asks for a large piece at once, keeps it in a **buffer** and hands data out from there. The loop reads one line at a time and reuses the same `String`:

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

Creating the `BufReader` reads nothing. The first read fills the buffer with as much as fits, and the next ones come from memory until it runs out. In the figure it has 16 bytes, to fit on the screen. The real one has 8 KiB today, a size the standard library doesn't promise to keep.

```figure buffered-reader
The buffer asks in big pieces and hands out one line at a time.
```

You can measure the difference. Reading a file of 1 million bytes, one at a time, took 304 milliseconds on this machine with a plain `File`, and 3 with the same loop over a `BufReader`.

For writing there is `BufWriter`, which gathers small writes and sends them all at once. It brings something new to watch for: until the buffer fills up, what you wrote is only in your program's memory. When it is dropped, `BufWriter` writes whatever is left, but `drop` has no way of returning an error, and a full disk would go by in silence. Always finish with `flush()?`:

```rust,playground
use std::fs::{self, File};
use std::io::{BufWriter, Write};

fn main() -> std::io::Result<()> {
    let path = std::env::temp_dir().join(format!("learnrust-bufwriter-{}.txt", std::process::id()));
    let mut output = BufWriter::new(File::create(&path)?);
    for i in 1..=3 {
        writeln!(output, "line {i}")?;
    }
    println!("before flush: {} bytes", fs::metadata(&path)?.len());
    output.flush()?;
    println!("after: {} bytes", fs::metadata(&path)?.len());
    fs::remove_file(&path)
}
```

> Watch out for `Path::join`: if the argument is an absolute path (such as `"/etc/hosts"`), `join` replaces the base path instead of appending to it.

## Saving without breaking

Writing over a file has a dangerous gap: opening it for writing already empties it, and if the program stops before the end, neither the old version nor the new one is left. The way out is to write to a temporary file in the same folder and, once it is ready, switch the name with `fs::rename`. The switch is indivisible: whoever opens the file finds one version or the other.

Against a power cut, one step is missing. The system has a buffer of its own, and a `write` that succeeded may not have reached the disk yet. `file.sync_all()?` waits until it has, and it must come **before** the `rename`.

```figure safe-save
Move one step at a time and read what would be left if everything stopped there.
```

```rust,playground
use std::fs::{self, File};
use std::io::{self, Write};
use std::path::Path;

fn save(path: &Path, text: &str) -> io::Result<()> {
    let temporary = path.with_extension("json.tmp");
    let mut file = File::create(&temporary)?;
    file.write_all(text.as_bytes())?;
    file.sync_all()?;
    fs::rename(&temporary, path)
}

fn main() -> io::Result<()> {
    let path = std::env::temp_dir().join(format!("learnrust-config-{}.json", std::process::id()));
    save(&path, "{\"theme\":\"light\"}")?;
    save(&path, "{\"theme\":\"dark\"}")?;
    println!("{}", fs::read_to_string(&path)?);
    fs::remove_file(&path)
}
```

`sync_all` is slow, because it waits for the actual disk. Use it on what can't be lost, once per save, not on every line.

## Serde and JSON

In practice, Rust programs almost always exchange JSON with `serde` and `serde_json`. `serde` generates serialization and deserialization code at compile time via `#[derive(Serialize, Deserialize)]`, with no runtime reflection.

Both are crates, libraries that do not come with Rust. rustc alone can't find them: what downloads and links a crate is Cargo, and only the ones `Cargo.toml` declares. That is why the example below has no **Run** here. To run it, copy it to the Playground, choose **Cargo** instead of **rustc**, open the `Cargo.toml` tab and put these two dependencies under the `[dependencies]` line, which is already there:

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

The first run needs a connection, to download the crates. Without the lines in `Cargo.toml`, the compiler answers E0432, *unresolved import `serde`*, at the `use`, and E0433, *cannot find module or crate `serde_json`*, where the name shows up in the middle of the code.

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
- **Clippy (`cargo clippy`)** checks hundreds of common patterns and suggests cleaner, safer or faster rewrites, such as preferring `.is_empty()` over `.len() == 0`, dropping needless `.clone()` on `Copy` types and simplifying single-arm `match` expressions.

```console
$ cargo fmt
$ cargo fmt --check
$ cargo clippy --all-targets -- -D warnings
```

In the **Playground**, the **Format** and **Clippy** buttons in the tab bar run your locally installed `rustfmt` and `cargo clippy` directly. Try typing `if v.len() == 0` in the Playground and clicking **Clippy** to see the lint appear with a clickable line link.
