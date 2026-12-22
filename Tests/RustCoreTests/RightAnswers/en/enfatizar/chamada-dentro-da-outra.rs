fn emphasize(mut text: String) -> String {
    text.push('!');
    text
}

// What one call returns goes straight into the other.
fn emphasize_twice(text: String) -> String {
    emphasize(emphasize(text))
}

fn main() {}
