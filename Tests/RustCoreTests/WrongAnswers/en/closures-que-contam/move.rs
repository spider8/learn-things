// move copies the total into the closure: the total outside stays at zero.
fn count_vowels(text: &str) -> usize {
    let mut total = 0;
    let mut count = move |c: char| {
        if "aeiouáéíóúàèìòùäëïöü".contains(c.to_ascii_lowercase()) {
            total += 1;
        }
    };
    for c in text.chars() {
        count(c);
    }
    total
}

fn main() {}
