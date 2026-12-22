fn emphasize(mut text: String) -> String {
    text.push('!');
    text
}

// The fold hands ownership from one call to the other.
fn emphasize_twice(text: String) -> String {
    (0..2).fold(text, |text, _| emphasize(text))
}

fn main() {}
