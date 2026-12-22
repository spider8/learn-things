fn enfatizar(mut texto: String) -> String {
    texto.push('!');
    texto
}

// O fold passa a posse de uma chamada para a outra.
fn enfatizar_duas_vezes(texto: String) -> String {
    (0..2).fold(texto, |texto, _| enfatizar(texto))
}

fn main() {}
