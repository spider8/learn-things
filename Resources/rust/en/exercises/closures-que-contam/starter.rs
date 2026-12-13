// Make it compile: the closure changes the total.

fn count_vowels(text: &str) -> usize {
    let mut total = 0;
    let count = |c: char| {
        if c.to_lowercase().any(|v| "aeiouáéíóúàèìòùâêîôûãõäëïöü".contains(v)) {
            total += 1;
        }
    };
    for c in text.chars() {
        count(c);
    }
    total
}

fn main() {
    println!("{}", count_vowels("Programming in Rust"));
}
