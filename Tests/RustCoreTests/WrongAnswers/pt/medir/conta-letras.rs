fn medir(texto: String) -> (String, usize) {
    let tamanho = texto.chars().count();
    (texto, tamanho)
}

fn mais_longo(a: String, b: String) -> String {
    if b.chars().count() > a.chars().count() { b } else { a }
}

fn main() {}
