fn medir(texto: String) -> (String, usize) {
    (texto, 0)
}

// No empate, fica o segundo.
fn mais_longo(a: String, b: String) -> String {
    if b.len() >= a.len() { b } else { a }
}

fn main() {}
