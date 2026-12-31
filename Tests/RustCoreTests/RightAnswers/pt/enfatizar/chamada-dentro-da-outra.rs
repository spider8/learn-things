fn emphasize(mut text: String) -> String {
    text.push('!');
    text
}

// O retorno de uma chamada entra direto na outra.
fn emphasize_twice(text: String) -> String {
    emphasize(emphasize(text))
}

fn main() {}
