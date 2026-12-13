// Implement both functions returning pieces of the text itself, without creating a String.

fn first_word(text: &str) -> &str {
    text
}

fn last_word(text: &str) -> &str {
    text
}

fn main() {
    let sentence = String::from("borrowing is cheap");
    println!("[{}] [{}]", first_word(&sentence), last_word(&sentence));
}
