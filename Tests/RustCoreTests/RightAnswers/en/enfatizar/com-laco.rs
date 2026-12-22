fn emphasize(mut text: String) -> String {
    text.push('!');
    text
}

// Two rounds of the loop are two chained calls.
fn emphasize_twice(text: String) -> String {
    let mut text = text;
    for _ in 0..2 {
        text = emphasize(text);
    }
    text
}

fn main() {}
