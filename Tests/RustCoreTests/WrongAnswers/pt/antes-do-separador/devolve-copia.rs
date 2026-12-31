// Foge do lifetime devolvendo String: a assinatura muda e os testes não compilam.
fn before(text: &str, separator: &str) -> String {
    match text.find(separator) {
        Some(i) => text[..i].to_string(),
        None => text.to_string(),
    }
}

fn main() {}
