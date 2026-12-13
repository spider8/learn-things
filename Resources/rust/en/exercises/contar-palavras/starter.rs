use std::collections::HashMap;

// Count the words, ignoring the difference between uppercase and lowercase.

fn count_words(text: &str) -> HashMap<String, u32> {
    HashMap::new()
}

fn times(counts: &HashMap<String, u32>, word: &str) -> u32 {
    0
}

fn main() {
    let counts = count_words("The cat saw the rat and the rat ran");
    println!("rat: {}, the: {}, dog: {}", times(&counts, "rat"), times(&counts, "the"), times(&counts, "dog"));
}
