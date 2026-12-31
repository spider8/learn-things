// move copia o total para dentro da closure: o total de fora fica zero.
fn count_vowels(text: &str) -> usize {
    let mut total = 0;
    let mut count = move |c: char| {
        if "aeiouáéíóúâêôãõ".contains(c.to_ascii_lowercase()) {
            total += 1;
        }
    };
    for c in text.chars() {
        count(c);
    }
    total
}

fn main() {}
