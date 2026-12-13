fn emphasize(mut text: String) -> String {
    text.push('!');
    text
}

// Compiles, but the first call is lost: it comes out with only one mark.
fn emphasize_twice(text: String) -> String {
    emphasize(text)
}

fn main() {}
