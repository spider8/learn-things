fn emphasize(mut text: String) -> String {
    text.push('!');
    text
}

// Calls emphasize once and writes the second mark by hand.
fn emphasize_twice(text: String) -> String {
    emphasize(text) + "!"
}

fn main() {}
