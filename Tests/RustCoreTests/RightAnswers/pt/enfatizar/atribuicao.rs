fn emphasize(mut text: String) -> String {
    text.push('!');
    text
}

// A mesma variável recebe a posse de volta duas vezes.
fn emphasize_twice(mut text: String) -> String {
    text = emphasize(text);
    text = emphasize(text);
    return text;
}

fn main() {}
