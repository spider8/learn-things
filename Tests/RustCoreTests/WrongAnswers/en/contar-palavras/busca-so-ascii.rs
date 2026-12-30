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
    let counts = count_words("The cat saw the rat and the rat ran");
    println!("rat: {}, the: {}, dog: {}", times(&counts, "rat"), times(&counts, "the"), times(&counts, "dog"));
}
