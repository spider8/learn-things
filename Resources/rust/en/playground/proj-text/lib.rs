use std::collections::HashMap;

#[derive(Debug, PartialEq, Eq)]
pub struct TextReport {
    pub lines: usize,
    pub words: usize,
    pub chars: usize,
    pub top_words: Vec<(String, usize)>,
}

pub fn analyze(text: &str, top: usize) -> TextReport {
    let mut freq: HashMap<String, usize> = HashMap::new();
    let mut total = 0usize;
    for raw in text.split_whitespace() {
        let clean = raw.trim_matches(|c: char| !c.is_alphanumeric()).to_lowercase();
        if !clean.is_empty() {
            total += 1;
            *freq.entry(clean).or_insert(0) += 1;
        }
    }
    let mut ranking: Vec<_> = freq.into_iter().collect();
    ranking.sort_by(|a, b| b.1.cmp(&a.1).then_with(|| a.0.cmp(&b.0)));
    ranking.truncate(top);
    TextReport {
        lines: text.lines().count(),
        words: total,
        chars: text.chars().count(),
        top_words: ranking,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn folds_unicode() {
        let r = analyze("Café, café! Éclair.", 2);
        assert_eq!(r.words, 3);
        assert_eq!(r.top_words, vec![("café".into(), 2), ("éclair".into(), 1)]);
    }
}
