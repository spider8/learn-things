fn measure(text: String) -> (String, usize) {
    (text, 0)
}

// No empate, fica o segundo.
fn longer(a: String, b: String) -> String {
    if b.len() >= a.len() { b } else { a }
}

fn main() {}
