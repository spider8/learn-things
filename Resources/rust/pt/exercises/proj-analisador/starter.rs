use std::collections::HashMap;

#[derive(Debug, PartialEq, Eq)]
struct TextReport {
    lines: usize,
    words: usize,
    chars: usize,
    top_words: Vec<(String, usize)>,
}

fn analyze(text: &str, top: usize) -> TextReport {
    let _ = (text, top, HashMap::<String, usize>::new());
    TextReport {
        lines: 0,
        words: 0,
        chars: 0,
        top_words: Vec::new(),
    }
}

fn main() {
    println!("{:?}", analyze("Café, café! Rust.", 2));
}
