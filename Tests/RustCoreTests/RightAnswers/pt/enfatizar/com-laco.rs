fn emphasize(mut text: String) -> String {
    text.push('!');
    text
}

// Duas voltas do laço são duas chamadas encadeadas.
fn emphasize_twice(text: String) -> String {
    let mut text = text;
    for _ in 0..2 {
        text = emphasize(text);
    }
    text
}

fn main() {}
