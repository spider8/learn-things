fn vowels(text: &String) -> usize {
    let mut total = 0;
    for letter in text.chars() {
        if "aeiouAEIOUáéíóúâêôãõïÁÉÍÓÚ".contains(letter) {
            total += 1;
        }
    }
    total
}

fn add_period(text: &mut String) {
    if !text.ends_with('.') {
        text.push('.');
    }
}

fn main() {
    let mut sentence = String::from("Rust empresta");
    println!("{} vogais", vowels(&sentence));
    add_period(&mut sentence);
    println!("{sentence}");
}
