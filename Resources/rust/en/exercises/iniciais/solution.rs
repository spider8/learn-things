fn initials(name: &str) -> String {
    let mut result = String::new();
    for word in name.split_whitespace() {
        result.push_str(&word[..1]);
    }
    result
}

fn word_count(text: &str) -> usize {
    text.split_whitespace().count()
}

fn main() {
    let author = String::from("Ada King Lovelace");
    println!("{}", initials(&author));
    println!("{}", initials("Grace Brewster Hopper"));
    println!("{}", word_count("one two three"));
}
