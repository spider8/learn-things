fn emphasize(mut text: String) -> String {
    text.push('!');
    text
}

// Escreve os dois pontos à mão, sem chamar enfatizar.
fn emphasize_twice(text: String) -> String {
    let mut text = text;
    text.push_str("!!");
    text
}

fn main() {}
