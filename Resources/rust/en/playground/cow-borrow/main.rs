use std::borrow::Cow;

fn collapse_spaces(text: &str) -> Cow<'_, str> {
    if text.contains("  ") {
        let clean = text.split_whitespace().collect::<Vec<_>>().join(" ");
        Cow::Owned(clean)
    } else {
        Cow::Borrowed(text)
    }
}

fn main() {
    for input in ["Zero-copy Rust", "Rust   with   spaces"] {
        let res = collapse_spaces(input);
        let mode = match &res {
            Cow::Borrowed(_) => "borrowed (0 allocations)",
            Cow::Owned(_) => "owned (new String)",
        };
        println!("{input:?} => {res:?} [{mode}]");
    }
}
