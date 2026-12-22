fn enfatizar(mut texto: String) -> String {
    texto.push('!');
    texto
}

// Duas voltas do laço são duas chamadas encadeadas.
fn enfatizar_duas_vezes(texto: String) -> String {
    let mut texto = texto;
    for _ in 0..2 {
        texto = enfatizar(texto);
    }
    texto
}

fn main() {}
