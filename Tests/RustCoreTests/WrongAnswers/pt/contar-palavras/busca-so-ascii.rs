use std::collections::HashMap;

fn count_words(text: &str) -> HashMap<String, u32> {
    let mut counts = HashMap::new();
    for word in text.split_whitespace() {
        *counts.entry(word.to_lowercase()).or_insert(0) += 1;
    }
    counts
}

fn times(counts: &HashMap<String, u32>, word: &str) -> u32 {
    counts.get(&word.to_ascii_lowercase()).copied().unwrap_or(0)
}

fn main() {
    let counts = count_words("O rato roeu a roupa do rei de Roma o rato");
    println!("rato: {}, o: {}, gato: {}", times(&counts, "rato"), times(&counts, "o"), times(&counts, "gato"));
}
