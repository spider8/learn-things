fn first_word(text: &str) -> &str {
    for (i, byte) in text.bytes().enumerate() {
        if byte == b' ' {
            return &text[..i];
        }
    }
    text
}

fn last_word(text: &str) -> &str {
    let mut start = 0;
    for (i, byte) in text.bytes().enumerate() {
        if byte == b' ' {
            start = i + 1;
        }
    }
    &text[start..]
}

fn main() {
    let sentence = String::from("borrowing is cheap");
    println!("[{}] [{}]", first_word(&sentence), last_word(&sentence));
}
