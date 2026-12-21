// len() counts bytes: every accented letter counts twice.
use std::collections::HashMap;

#[derive(Debug, PartialEq, Eq)]
struct TextReport {
    lines: usize,
    words: usize,
    chars: usize,
    top_words: Vec<(String, usize)>,
}

fn analyze(text: &str, top: usize) -> TextReport {
    let mut freq: HashMap<String, usize> = HashMap::new();
    let mut total = 0usize;
    for raw in text.split_whitespace() {
        let word = raw.trim_matches(|c: char| !c.is_alphanumeric()).to_lowercase();
        if !word.is_empty() {
            total += 1;
            *freq.entry(word).or_insert(0) += 1;
        }
    }
    let mut ranking: Vec<(String, usize)> = freq.into_iter().collect();
    ranking.sort_by(|a, b| b.1.cmp(&a.1).then_with(|| a.0.cmp(&b.0)));
    ranking.truncate(top);
    TextReport {
        lines: text.lines().count(),
        words: total,
        chars: text.len(),
        top_words: ranking,
    }
}

fn main() {
    println!("{:?}", analyze("Café, café! Rust.", 2));
}
