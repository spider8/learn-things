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
    for input in ["Rust sem cópia", "Rust   com   espaços"] {
        let res = collapse_spaces(input);
        let mode = match &res {
            Cow::Borrowed(_) => "emprestado (0 alocações)",
            Cow::Owned(_) => "alocado (nova String)",
        };
        println!("{input:?} => {res:?} [{mode}]");
    }
}
