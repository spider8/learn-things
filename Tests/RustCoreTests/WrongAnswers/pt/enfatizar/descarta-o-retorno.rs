fn enfatizar(mut texto: String) -> String {
    texto.push('!');
    texto
}

// Compila, mas a primeira chamada se perde: sai com um ponto só.
fn enfatizar_duas_vezes(texto: String) -> String {
    enfatizar(texto)
}

fn main() {}
