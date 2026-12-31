fn vowels(text: &String) -> usize {
    text.chars().filter(|c| "aeiou".contains(*c)).count()
}

fn add_period(text: &mut String) {
    text.push('.');
}

fn main() {}
