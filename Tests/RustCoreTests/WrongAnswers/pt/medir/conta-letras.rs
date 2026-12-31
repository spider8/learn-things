fn measure(text: String) -> (String, usize) {
    let length = text.chars().count();
    (text, length)
}

fn longer(a: String, b: String) -> String {
    if b.chars().count() > a.chars().count() { b } else { a }
}

fn main() {}
