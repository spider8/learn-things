use std::collections::HashMap;

// Conte as palavras sem diferenciar maiúsculas de minúsculas.

fn count_words(text: &str) -> HashMap<String, u32> {
    HashMap::new()
}

fn times(counts: &HashMap<String, u32>, word: &str) -> u32 {
    0
}

fn main() {
    let counts = count_words("O rato roeu a roupa do rei de Roma o rato");
    println!("rato: {}, o: {}, gato: {}", times(&counts, "rato"), times(&counts, "o"), times(&counts, "gato"));
}
