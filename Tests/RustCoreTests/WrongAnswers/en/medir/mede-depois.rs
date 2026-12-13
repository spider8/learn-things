fn measure(text: String) -> (String, usize) {
    (text, 0)
}

// On a tie, the second one stays.
fn longer(a: String, b: String) -> String {
    if b.len() >= a.len() { b } else { a }
}

fn main() {}
