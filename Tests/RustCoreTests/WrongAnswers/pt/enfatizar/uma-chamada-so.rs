fn emphasize(mut text: String) -> String {
    text.push('!');
    text
}

// Chama enfatizar uma vez e escreve o segundo ponto à mão.
fn emphasize_twice(text: String) -> String {
    emphasize(text) + "!"
}

fn main() {}
