fn emphasize(mut text: String) -> String {
    text.push('!');
    text
}

// Compila, mas a primeira chamada se perde: sai com um ponto só.
fn emphasize_twice(text: String) -> String {
    emphasize(text)
}

fn main() {}
