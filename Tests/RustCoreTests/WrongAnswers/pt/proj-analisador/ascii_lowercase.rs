use std::collections::HashMap;
#[derive(Debug, PartialEq, Eq)]
struct TextReport { lines: usize, words: usize, chars: usize, top_words: Vec<(String, usize)> }
fn analyze(texto: &str, top: usize) -> TextReport {
    let mut freq: HashMap<String, usize> = HashMap::new();
    let mut total = 0;
    for raw in texto.split_whitespace() {
        let w = raw.trim_matches(|c: char| !c.is_alphanumeric()).to_ascii_lowercase();
        if !w.is_empty() { total += 1; *freq.entry(w).or_insert(0) += 1; }
    }
    let mut ranking: Vec<_> = freq.into_iter().collect();
    ranking.sort_by(|a, b| b.1.cmp(&a.1).then_with(|| a.0.cmp(&b.0)));
    ranking.truncate(top);
    TextReport { lines: texto.lines().count(), words: total, chars: texto.chars().count(), top_words: ranking }
}
