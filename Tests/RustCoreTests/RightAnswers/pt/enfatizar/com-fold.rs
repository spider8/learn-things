fn emphasize(mut text: String) -> String {
    text.push('!');
    text
}

// O fold passa a posse de uma chamada para a outra.
fn emphasize_twice(text: String) -> String {
    (0..2).fold(text, |text, _| emphasize(text))
}

fn main() {}
