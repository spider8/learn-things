fn emphasize(mut text: String) -> String {
    text.push('!');
    text
}

// The same variable takes ownership back twice.
fn emphasize_twice(mut text: String) -> String {
    text = emphasize(text);
    text = emphasize(text);
    return text;
}

fn main() {}
