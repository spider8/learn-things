// Dodges the lifetime by returning a String: the signature changes and the tests do not compile.
fn before(text: &str, separator: &str) -> String {
    match text.find(separator) {
        Some(i) => text[..i].to_string(),
        None => text.to_string(),
    }
}

fn main() {}
