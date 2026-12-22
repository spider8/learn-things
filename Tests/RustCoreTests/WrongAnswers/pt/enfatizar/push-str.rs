fn enfatizar(mut texto: String) -> String {
    texto.push('!');
    texto
}

// Escreve os dois pontos à mão, sem chamar enfatizar.
fn enfatizar_duas_vezes(texto: String) -> String {
    let mut texto = texto;
    texto.push_str("!!");
    texto
}

fn main() {}
