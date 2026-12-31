// A última palavra começa no último espaço, com o espaço junto.
fn first_word(text: &str) -> &str {
    match text.find(' ') {
        Some(i) => &text[..i],
        None => text,
    }
}

fn last_word(text: &str) -> &str {
    match text.rfind(' ') {
        Some(i) => &text[i..],
        None => text,
    }
}

fn main() {}
