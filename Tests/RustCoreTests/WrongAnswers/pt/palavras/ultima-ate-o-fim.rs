// A última palavra começa no último espaço, com o espaço junto.
fn primeira_palavra(texto: &str) -> &str {
    match texto.find(' ') {
        Some(i) => &texto[..i],
        None => texto,
    }
}

fn ultima_palavra(texto: &str) -> &str {
    match texto.rfind(' ') {
        Some(i) => &texto[i..],
        None => texto,
    }
}

fn main() {}
