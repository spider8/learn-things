fn emphasize(mut text: String) -> String {
    text.push('!');
    text
}

// Writes both marks by hand, without calling emphasize.
fn emphasize_twice(text: String) -> String {
    let mut text = text;
    text.push_str("!!");
    text
}

fn main() {}
